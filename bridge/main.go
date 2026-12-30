package main

import (
	"encoding/json"
	"fmt"
	"os"
	"strconv"

	"github.com/alvarorichard/Goanime/v2/pkg/goanime"
	"github.com/alvarorichard/Goanime/v2/pkg/goanime/types"
)

type result struct {
	Title  string `json:"title"`
	URL    string `json:"url"`
	Source string `json:"source"`
}

type episodeResult struct {
	Title  string `json:"title"`
	URL    string `json:"url"`
	Number string `json:"number"`
	Season int    `json:"season"`
	Audio  string `json:"audio"`
}

func main() {
	if len(os.Args) < 3 {
		fmt.Fprintln(os.Stderr, "usage: bridge search <query> | episodes <source> <title> <url> | stream <source> <title> <url> <episode-number>")
		os.Exit(2)
	}
	client := goanime.NewClient()
	var output any
	var err error
	switch os.Args[1] {
	case "search":
		items, searchErr := client.SearchAnime(os.Args[2], nil)
		err = searchErr
		for _, item := range items {
			output = appendResult(output, result{Title: item.Name, URL: item.URL, Source: item.Source})
		}
	case "episodes", "stream":
		if (os.Args[1] == "episodes" && len(os.Args) < 5) || (os.Args[1] == "stream" && len(os.Args) < 10) {
			fmt.Fprintln(os.Stderr, "source, title, URL, episode, quality, and mode required")
			os.Exit(2)
		}
		source, parseErr := types.ParseSource(os.Args[2])
		err = parseErr
		if err == nil {
			matches, e := client.SearchAnime(os.Args[3], &source)
			err = e
			var anime *types.Anime
			for _, item := range matches {
				if item.URL == os.Args[4] {
					anime = item
					break
				}
			}
			if err == nil && anime == nil {
				err = fmt.Errorf("selected title no longer appears in the source search")
			}
			if err == nil {
				var episodes []*types.Episode
				if source.IsCatalog() {
					seasons, seasonErr := client.GetSeasons(anime)
					if seasonErr != nil {
						err = seasonErr
					} else if len(seasons) > 0 {
						for _, season := range seasons {
							audio := "Legendado"
							if len(season.Audios) > 0 && !contains(season.Audios, audio) {
								audio = season.Audios[0]
							}
							seasonEpisodes, seasonErr := client.GetSeasonEpisodes(anime, season.Number, audio)
							if seasonErr != nil {
								err = seasonErr
								break
							}
							episodes = append(episodes, seasonEpisodes...)
						}
					} else {
						episodes, err = client.GetAnimeEpisodes(anime.URL, source)
					}
				} else {
					episodes, err = client.GetAnimeEpisodes(anime.URL, source)
				}
				e := err
				err = e
				if err == nil && os.Args[1] == "episodes" {
					for _, item := range episodes {
						output = appendResult(output, episodeResult{Title: "", URL: item.URL, Number: item.Number, Season: item.Season, Audio: item.Audio})
					}
				} else if err == nil {
					number, _ := strconv.ParseFloat(os.Args[5], 64)
					seasonNumber, _ := strconv.Atoi(os.Args[6])
					audio := os.Args[7]
					if source.IsCatalog() && seasonNumber > 0 {
						episodes, e = client.GetSeasonEpisodes(anime, seasonNumber, audio)
						if e != nil {
							err = e
						}
					}
					var episode *types.Episode
					for _, item := range episodes {
						n, _ := strconv.ParseFloat(item.Number, 64)
						if n == number {
							episode = item
							break
						}
					}
					if episode == nil {
						err = fmt.Errorf("episode not found")
					} else {
						requestedAudio := audio
						if os.Args[9] == "dub" {
							requestedAudio = "Dublado"
						} else if os.Args[9] == "sub" {
							requestedAudio = "Legendado"
						}
						options := &goanime.StreamOptions{Quality: os.Args[8], Mode: os.Args[9], Audio: requestedAudio}
						url, metadata, e := client.GetEpisodeStreamURL(anime, episode, options)
						err = e
						output = map[string]any{"url": url, "metadata": metadata}
					}
				}
			}
		}
	default:
		err = fmt.Errorf("unknown command")
	}
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
	if output == nil {
		output = []result{}
	}
	if err := json.NewEncoder(os.Stdout).Encode(output); err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
}

func contains(values []string, target string) bool {
	for _, value := range values {
		if value == target {
			return true
		}
	}
	return false
}

func appendResult(current any, item any) any {
	if current == nil {
		return []any{item}
	}
	return append(current.([]any), item)
}
