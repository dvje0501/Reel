# Reel

A local macOS web app for saving individual recorded videos from YouTube, Vimeo, and other sites supported by yt-dlp. Choose a resolution limit or use the best available quality. Downloads go to `~/Downloads/Reel`.

## Run on macOS

[Download Reel.zip](https://github.com/dvje0501/Reel/releases/latest/download/Reel.zip) and unzip it in Finder. The archive includes the launcher, this guide, and the MIT license. Dependencies are installed separately.

With Homebrew installed, install the dependencies.

```sh
brew install python yt-dlp deno ffmpeg
```

Double-click `Reel.command` in Finder or run `bash Reel.command` from this directory. Leave Terminal open while you use the app. Press Control-C in Terminal to stop the local server.

Paste a full video link, click **Find video**, select a quality, then click **Download video**. FFmpeg lets Reel combine separate video and audio tracks. Without it, Reel selects formats that already include audio.

## Vimeo and privacy

Try the full share link with browser access off first. For videos requiring sign-in, you can optionally select a browser where you are logged into Vimeo. This gives yt-dlp access to the browser profile's cookies, including cookies for other sites. Consider using a separate browser profile dedicated to Vimeo as the default profile of that browser. Never commit cookies, credentials, or private video links.

Reel listens on the Mac's loopback address. Use trusted links and only download material you have permission to save. Site restrictions and changes may prevent some downloads. Playlists and live streams are unsupported.

## Development

Run `bash tests/check.sh` from the repository root with Python 3.11+, Node.js, Bash, Git, and yt-dlp installed. The checks use a temporary directory and a local download fixture. They do not read browser cookies or contact video platforms.

GitHub Actions checks pushes to main and pull requests. Pushing a version tag such as `v1.0.1` runs the same checks and publishes a GitHub release with Reel.zip if they pass.

## License

Reel is available under the [MIT License](LICENSE). Separately installed tools retain their own licenses.
