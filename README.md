# Reel

A local macOS web app for saving individual recorded videos from YouTube, Vimeo, and other sites supported by yt-dlp. Choose a resolution limit or use the best available quality. Downloads go to `~/Downloads/Reel`.

## Run on macOS

With Homebrew installed, install the dependencies.

```sh
brew install python yt-dlp deno ffmpeg
```

Double-click `Reel.command` in Finder or run `bash Reel.command` from this directory. Leave Terminal open while you use the app. Press Control-C in Terminal to stop the local server.

Paste a full video link, click **Find video**, select a quality, then click **Download video**. FFmpeg lets Reel combine separate video and audio tracks. Without it, Reel selects formats that already include audio.

## Vimeo and privacy

Try the full share link with browser access off first. For videos requiring sign-in, you can optionally select a browser where you are logged into Vimeo. This gives yt-dlp access to the browser profile's cookies, including cookies for other sites. Consider using a separate browser profile dedicated to Vimeo as the default profile of that browser. Never commit cookies, credentials, or private video links.

Reel listens on the Mac's loopback address. Use trusted links and only download material you have permission to save. Site restrictions and changes may prevent some downloads. Playlists and live streams are unsupported.
