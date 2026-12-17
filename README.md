# MimiLab

Practice listening in multiple languages with YouTube videos. Follow a synchronized transcript, replay a difficult line, and record yourself saying it back.

## Run locally

Use Node.js 22 or 24 with npm. Clone the repository and start the server.

```sh
git clone https://github.com/chinazane/Mimilab.git
cd Mimilab
npm ci
npm start
```

Open [MimiLab on localhost](http://127.0.0.1:3142). The included JLPT N5 dialogue about planning a cherry blossom picnic uses your browser’s Japanese speech voice. No API key is required.

## Practice with a video

1. Select **Import YouTube** and paste a video link. Select a caption language and a translation language, or turn translation off. You can also attach an SRT or VTT file.
2. Choose **Load video** to practice now or **Save for later** to add it to **Library**.
3. Listen once with the reading aids hidden. Reveal the translation to check what you heard. Japanese lessons also offer **Furigana** and **Romaji**.
4. Select a transcript line to jump to it. Use **Repeat** to loop the line and **Speed** to change the playback rate.
5. For Japanese, select **Explain** to see parts of speech and dictionary forms. Select **Shadow** to record your voice, then **Stop** to listen back. Recording requires microphone permission and HTTPS or localhost.

Open **Library** to resume a video with its saved language choices. To change them, select **Import YouTube** again while the video is open.

**Auto** uses the first available YouTube track for a new video. Existing Japanese lessons can reuse their cached track. For subtitle files, select the source language explicitly if needed. **Other language code** accepts codes such as `en-GB` for regional tracks. YouTube must offer the selected track, and translation availability depends on Google Translate.

## Captions and privacy

- MimiLab reads existing captions. It does not transcribe audio. If YouTube blocks caption access or the track is missing, import the video again with an SRT or VTT file. The video must allow embedded playback.
- The server processes Japanese subtitle text with Kuromoji and WanaKana. With translation enabled, MimiLab sends caption text, including uploaded subtitles, to Google Translate. Machine-generated readings and translations can contain mistakes.
- The browser stores your library, playback positions, and imported subtitle lines for the current site. They do not sync between devices or between localhost and a hosted site. Clearing site data removes them.
- Shadow recordings stay in the browser. The browser keeps successful YouTube transcripts by video and caption language until site storage is cleared or evicted. The server caches downloaded YouTube captions in `.captions/` so later requests for the same video can reuse them.

## Deploy on Render

MimiLab needs a running Node.js server for captions, Japanese word analysis, and translation. Connect this repository to Render as a **Web Service** or use the included [Blueprint](render.yaml).

| Setting | Value |
| --- | --- |
| Branch | `main` |
| Runtime | Node.js |
| Build command | `npm ci` |
| Start command | `npm start` |
| Health check path | `/` |

The Blueprint requests the free plan and uses the service name `mimilab`. The server reads `PORT` from the hosting environment. The caption cache can disappear when the host resets the filesystem.

MimiLab has no sign-in or access controls. Anyone who can reach a public deployment can use its playback and translation endpoints.

### Optional fallback for YouTube rate limits

Create an API key in the [Supadata dashboard](https://dash.supadata.ai/), then add it to Render as `SUPADATA_API_KEY`. You can add it directly to the **Mimilab** web service under **Environment Variables**, or add it to an environment group and link that group to the service under **Linked Environment Groups**. Choose **Link, rebuild, and deploy** (or save and deploy after adding a service variable) so the running server receives the key. If you use a project environment group, make sure it is linked to the Mimilab service in that environment. Leave the variable unset to keep direct YouTube retrieval only. Never put the key in Git, browser code, or a chat.

After a YouTube 429, an uncached lookup can send the video URL and preferred language to [Supadata](https://docs.supadata.ai/get-transcript). MimiLab requests existing timed captions only (`mode=native`). It does not request AI-generated transcripts. Uploaded subtitles bypass this provider. The same server cache stores successful results. On public deployments, all visitors share the account's quota. Use the free plan without paid overages and check [current limits](https://supadata.ai/pricing).
