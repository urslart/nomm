#!/usr/bin/env node
// Node bridge for running Vega provider JS modules (dist/<value>/*.js).
// Reads one JSON request from stdin, writes JSON result to stdout.
const fs = require("fs");
const os = require("os");
const path = require("path");
const crypto = require("crypto");
const vm = require("vm");
let cheerio;
try {
  cheerio = require("cheerio");
} catch (err) {
  console.log(JSON.stringify({ error: "cheerio is not installed. Run: npm install" }));
  process.exit(0);
}

const CACHE_DIR = path.join(os.homedir(), ".cache", "nomm", "vega");
const CACHE_TTL_MS = 10 * 60 * 1000;

function moduleCachePath(url) {
  const hash = crypto.createHash("sha1").update(url).digest("hex");
  return path.join(CACHE_DIR, hash + ".js");
}

async function fetchModuleText(url) {
  try {
    const stat = fs.statSync(moduleCachePath(url));
    if (Date.now() - stat.mtimeMs < CACHE_TTL_MS) {
      return fs.readFileSync(moduleCachePath(url), "utf8");
    }
  } catch (e) {}
  const res = await fetch(url, { headers: { "User-Agent": "nomm/1.0" } });
  if (!res.ok) {
    const err = new Error(`module HTTP ${res.status}: ${url}`);
    err.status = res.status;
    throw err;
  }
  const text = await res.text();
  try {
    fs.mkdirSync(CACHE_DIR, { recursive: true });
    fs.writeFileSync(moduleCachePath(url), text);
  } catch (e) {}
  return text;
}

function makeAxios() {
  async function request(config) {
    let url = typeof config === "string" ? config : config.url;
    const cfg = typeof config === "string" ? {} : (config || {});
    if (cfg.params) {
      const qs = new URLSearchParams();
      for (const [k, v] of Object.entries(cfg.params)) {
        if (v === undefined || v === null) continue;
        if (Array.isArray(v)) v.forEach(x => qs.append(k, String(x)));
        else qs.append(k, String(v));
      }
      const s = qs.toString();
      if (s) url += (url.includes("?") ? "&" : "?") + s;
    }
    const method = String(cfg.method || "GET").toUpperCase();
    const headers = {};
    for (const [k, v] of Object.entries(cfg.headers || {})) {
      if (v !== undefined && v !== null) headers[k] = String(v);
    }
    let body;
    if (cfg.data !== undefined && cfg.data !== null) {
      if (typeof cfg.data === "string" || cfg.data instanceof Uint8Array) {
        body = cfg.data;
      } else if (cfg.data instanceof URLSearchParams) {
        body = cfg.data.toString();
        if (!Object.keys(headers).some(k => k.toLowerCase() === "content-type")) headers["Content-Type"] = "application/x-www-form-urlencoded";
      } else {
        body = JSON.stringify(cfg.data);
        if (!Object.keys(headers).some(k => k.toLowerCase() === "content-type")) headers["Content-Type"] = "application/json";
      }
    }
    const response = await fetch(url, { method, headers, body, signal: cfg.signal });
    const responseType = String(cfg.responseType || "").toLowerCase();
    let data;
    if (responseType === "arraybuffer") {
      data = Buffer.from(await response.arrayBuffer());
    } else if (responseType === "stream") {
      data = response.body;
    } else {
      const text = await response.text();
      const ct = (response.headers.get("content-type") || "").toLowerCase();
      if (ct.includes("json")) {
        try { data = JSON.parse(text); } catch (e) { data = text; }
      } else {
        data = text;
      }
    }
    const result = {
      data,
      status: response.status,
      statusText: response.statusText,
      headers: Object.fromEntries(response.headers.entries()),
      config: cfg,
      request: response,
    };
    const validate = cfg.validateStatus;
    const ok = validate ? validate(response.status) : (response.status >= 200 && response.status < 300);
    if (!ok) {
      const err = new Error(`Request failed with status code ${response.status}`);
      err.response = result;
      err.config = cfg;
      throw err;
    }
    return result;
  }
  const axios = (url, config) => {
    if (typeof url === "string") return request({ ...(config || {}), url });
    return request(url || {});
  };
  axios.defaults = { headers: { common: {} } };
  axios.interceptors = { request: { use: () => 0 }, response: { use: () => 0 } };
  axios.request = request;
  axios.get = (url, config) => request({ ...(config || {}), method: "GET", url });
  axios.post = (url, data, config) => request({ ...(config || {}), method: "POST", url, data });
  axios.put = (url, data, config) => request({ ...(config || {}), method: "PUT", url, data });
  axios.delete = (url, config) => request({ ...(config || {}), method: "DELETE", url });
  axios.create = () => makeAxios();
  return axios;
}

function makeKvStore(initial) {
  const store = { ...(initial || {}) };
  return {
    async get(key) { return store[key]; },
    async set(key, value) { store[key] = value; },
    async delete(key) { delete store[key]; },
    async clear() { for (const k of Object.keys(store)) delete store[k]; },
    async keys() { return Object.keys(store); },
    _dump() { return store; },
  };
}

function makeProviderContext(kv) {
  const axios = makeAxios();
  const kvStore = makeKvStore(kv);
  return {
    cheerio,
    axios,
    request: axios,
    kvStore,
    commonHeaders: {},
    utils: { axios, cheerio },
    openWebView: async () => { throw new Error("openWebView is not available in nomm"); },
    signal: AbortSignal.timeout(20000),
  };
}

function runModuleCode(code, filename, providerContext) {
  const exportsObj = {};
  const moduleObj = { exports: exportsObj };
  const safeConsole = { log: () => {}, warn: () => {}, error: () => {}, info: () => {}, debug: () => {} };
  const sandbox = {
    console: safeConsole,
    Buffer,
    URL,
    URLSearchParams,
    TextEncoder,
    TextDecoder,
    setTimeout,
    clearTimeout,
    setInterval,
    clearInterval,
    AbortController,
    AbortSignal,
    fetch,
    cheerio,
    axios: providerContext.axios,
    exports: exportsObj,
    module: moduleObj,
    providerContext,
    crypto: globalThis.crypto,
    atob: (s) => Buffer.from(s, "base64").toString("binary"),
    btoa: (s) => Buffer.from(s, "binary").toString("base64"),
  };
  sandbox.globalThis = sandbox;
  vm.createContext(sandbox);
  vm.runInContext(code, sandbox, { filename, timeout: 20000 });
  const ex = sandbox.module && sandbox.module.exports ? sandbox.module.exports : sandbox.exports;
  return ex || {};
}

async function loadProviderModule(baseUrl, value, version, moduleName) {
  const cacheBust = encodeURIComponent(version || "0");
  const url = `${baseUrl.replace(/\/+$/, "")}/${moduleName}.js?v=${cacheBust}`;
  const code = await fetchModuleText(url);
  return code;
}

async function main() {
  const raw = fs.readFileSync(0, "utf8");
  const req = JSON.parse(raw || "{}");
  const {
    action, base_url, value, version, query, link, type, kv,
  } = req;
  if (!base_url || !value) throw new Error("base_url and value are required");
  const px = makeProviderContext(kv || {});
  const result = { ok: true };
  if (action === "search") {
    const code = await loadProviderModule(base_url, value, version, "posts");
    const lib = runModuleCode(code, `${value}/posts.js`, px);
    const fn = lib.getSearchPosts || lib.searchPosts;
    if (typeof fn !== "function") throw new Error("provider has no getSearchPosts export");
    const posts = await fn({ searchQuery: query, page: 1, signal: AbortSignal.timeout(20000), providerContext: px });
    result.posts = posts || [];
  } else if (action === "stream") {
    const code = await loadProviderModule(base_url, value, version, "stream");
    const lib = runModuleCode(code, `${value}/stream.js`, px);
    const fn = lib.getStream;
    if (typeof fn !== "function") throw new Error("provider has no getStream export");
    const streams = await fn({ link, type: type || "movie", signal: AbortSignal.timeout(20000), providerContext: px, isDownload: false });
    result.streams = streams || [];
  } else if (action === "meta") {
    const code = await loadProviderModule(base_url, value, version, "meta");
    const lib = runModuleCode(code, `${value}/meta.js`, px);
    const fn = lib.getMeta;
    if (typeof fn !== "function") throw new Error("provider has no getMeta export");
    const meta = await fn({ link, providerContext: px });
    result.meta = meta || {};
  } else if (action === "episodes") {
    const code = await loadProviderModule(base_url, value, version, "episodes");
    const lib = runModuleCode(code, `${value}/episodes.js`, px);
    const fn = lib.getEpisodes;
    if (typeof fn !== "function") throw new Error("provider has no getEpisodes export");
    const episodes = await fn({ link, providerContext: px });
    result.episodes = episodes || [];
  } else if (action === "settings") {
    try {
      const code = await loadProviderModule(base_url, value, version, "settings");
      const lib = runModuleCode(code, `${value}/settings.js`, px);
      const fn = lib.getSettingsSchema;
      result.settings = typeof fn === "function" ? await fn({ providerContext: px }) : [];
    } catch (e) {
      result.settings = [];
    }
  } else {
    throw new Error("unknown action: " + action);
  }
  result.kv = px.kvStore._dump();
  process.stdout.write(JSON.stringify(result));
}

main().catch((err) => {
  process.stdout.write(JSON.stringify({
    error: String(err && err.message ? err.message : err),
    stack: err && err.stack ? String(err.stack).slice(0, 1500) : undefined,
  }));
  process.exit(0);
});
