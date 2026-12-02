# Voice routes

`/voice-config` (F3) has four areas:

1. **Ruta de respuestas**: OpenCode (any provider/model/variant), AGY ACP, Codex app-server or **Claude Agent ACP**, each with a persistent conversation during Live. New profiles default to OpenAI GPT-5.6 Luna `low`.
2. **Transcripción STT**: STT engine and model only. It no longer changes the response route.
3. **Voz TTS**: engine (`auto`, `agent-tts`, `espeak-ng`), Piper voice per language (es/en/de/ja/ko), base language (`es`, `en`, `de` or `auto`), speed, and a test phrase.
4. **Leer respuestas en voz alta**: on/off, also `/voice-read` (alias `/tts`). Reads every chat reply aloud with the same voices, whatever provider/model OpenCode is using. It needs no Live session and no Claude Agent. It is paused while Live is active.

F5 sends the transcript using the current chat model.

## Claude Agent ACP

It needs `claude-agent-acp` (`npm i -g @agentclientprotocol/claude-agent-acp`) and a logged-in Claude Code account. Usage counts against that account. The model and effort lists are read live from the adapter (`session/new` → `configOptions`). If the adapter does not answer, a local list is used. The session is forced to mode `default` because `~/.claude/settings.json` starts in `bypassPermissions`. Every `session/request_permission` is answered `cancelled`, so Live never edits files or runs commands. Mode `plan` is avoided: Claude Code switches to its planning model there and ignores the chosen one. With `OPENCODE_VOICE_ALLOW_FALLBACK=1` the chosen ACP agent goes first, then claude → agy → codex. `OPENCODE_CLAUDE_ACP_BIN` overrides the executable.

## TTS (agent-tts)

`agent-tts` (`local/.local/bin/agent-tts`, with `claude-tts` as a symlink to it) is the single TTS for Claude Code (Stop hook, `/live`), OpenCode Live and the read-aloud mode. The voice catalog lives only there. The menu reads it with `agent-tts --voices-tsv` and passes its choices as `AGENT_TTS_*` variables. Live calls `agent-tts --text --sync` so the microphone resumes only after playback ends. Read-aloud calls it without `--sync`, so a new reply cuts off the previous one. Install missing voices with `agent-tts --install <voice>`. On Windows and Termux, `auto` keeps SAPI and `termux-tts-speak`.

Live transcribes full speech segments and plays the model response when the turn ends. A lower response variant reduces model effort, while transcription and playback have their own latency.

The response selector lists every provider and chat model reported by OpenCode. Disabled models are visible and must be enabled in OpenCode before use.

Linux defaults to local faster-whisper (`small`, Spanish). NixOS supplies a Python 3.12 environment with `faster-whisper` and sets `OPENCODE_VOICE_PYTHON` from Home Manager. On Bazzite/CachyOS, install the pinned runtime with `bash home/install-opencode-voice-runtime.sh`; it writes the same variable to `~/.config/environment.d/80-opencode-voice.conf`. The helper must stay next to `~/.local/bin/opencode-voice`, which also detects the venv before the session reloads that environment file.

Termux preserves ALSA capture, `termux-tts-speak`, its Bun shebang and Gemini STT default. Configure the Gemini API key or choose OpenAI STT with its API key. The Termux branch adds optional local STT through its Ubuntu `proot` runtime: run `bash home/termux-basic-setup.sh --voice-only` from that branch. It pins faster-whisper 1.2.1 with PyAV 13.1.0 and checks the runtime. `voice-python-termux` is selected automatically; `OPENCODE_VOICE_PYTHON` can override it. Android microphone and TTS still need a device test.

The saved STT preference wins over shell variables, including `VOICE_PROVIDER=gemini`. If you already have a copy in `~/.local/bin`, update it together with the helper. From the root of the checked-out dotfiles branch:

```sh
install -d "$HOME/.local/bin"
install -m 755 local/.local/bin/opencode-voice "$HOME/.local/bin/opencode-voice"
install -m 644 local/.local/bin/voice-stt-faster-whisper.py "$HOME/.local/bin/voice-stt-faster-whisper.py"
"$HOME/.local/bin/opencode-voice" check-stt
```

Use the check for local Whisper. A failure reports that the installed transcriber, helper or compatible Python runtime needs attention. In Termux, run this from the host Android shell to check its actual paths and dependencies.

Use `opencode-voice doctor` on the target machine, then test two F4 turns and F5 dictation. A successful build does not validate the Android microphone or TTS service.
