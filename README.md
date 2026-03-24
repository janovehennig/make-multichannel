# make-multichannel

A bash script that combines numbered WAV files into a single multichannel WAV file using ffmpeg. Useful for creating multichannel deliverables from individual mono or multi-channel stems — for example, assembling Dolby Atmos beds from per-channel exports.

## Requirements

- macOS (or any system with bash)
- [ffmpeg](https://ffmpeg.org) installed (`brew install ffmpeg`)

## Quick start

Place the script in a folder with your numbered WAV files and run:

```bash
bash make-multichannel.sh
```

With no arguments, an interactive menu guides you through all settings. Press Enter at each step to accept the default.

## CLI usage

```bash
bash make-multichannel.sh [-r sample_rate] [-b bit_depth] [-c channels_per_file] [-f file_list] [-h]
```

| Flag | Default | Description |
|------|---------|-------------|
| `-r` | `48000` | Sample rate (e.g. 44100, 48000, 96000) |
| `-b` | `pcm_s24le` | Output bit depth / codec |
| `-c` | `1` | Number of channels in each input file |
| `-f` | — | Comma-separated list of custom input filenames |
| `-h` | — | Show help |

When any flag is provided, the script runs directly without the interactive menu.

### Examples

```bash
# Mono files (1.wav, 2.wav ...), default settings (48kHz, 24-bit)
bash make-multichannel.sh

# Stereo files (1-2.wav, 3-4.wav ...), default settings
bash make-multichannel.sh -c 2

# 6-channel files (1-6.wav, 7-12.wav ...), 96kHz 32-bit float
bash make-multichannel.sh -c 6 -r 96000 -b pcm_f32le

# Custom file list with stereo inputs
bash make-multichannel.sh -c 2 -f "drums.wav,bass.wav,keys.wav,vox.wav"

# Mono files at CD quality
bash make-multichannel.sh -c 1 -r 44100 -b pcm_s16le
```

## File naming convention

The `-c` flag determines which filenames the script expects. It starts at channel 1 and increments by the channel count until a file is not found:

| `-c` | Expected files |
|------|----------------|
| `1` | `1.wav`, `2.wav`, `3.wav` ... |
| `2` | `1-2.wav`, `3-4.wav`, `5-6.wav` ... |
| `4` | `1-4.wav`, `5-8.wav`, `9-12.wav` ... |
| `6` | `1-6.wav`, `7-12.wav`, `13-18.wav` ... |
| `12` | `1-12.wav`, `13-24.wav` ... |

When using `-f`, files can have any name and are merged in the order listed.

## Bit depth options

| `-b` value | Format |
|------------|--------|
| `pcm_s16le` | 16-bit integer |
| `pcm_s24le` | 24-bit integer (default) |
| `pcm_s32le` | 32-bit integer |
| `pcm_f32le` | 32-bit float |
| `pcm_f64le` | 64-bit float |

## Interactive mode

When run without arguments, the script presents a step-by-step menu:

1. **Sample rate** — choose from 44100, 48000, 96000, or enter a custom value
2. **Bit depth** — choose from 16-bit int, 24-bit int, 32-bit int, 32-bit float, or 64-bit float
3. **Input mode** — numbered files or custom file list
4. **Channels per file** — mono, stereo, or a custom channel count
5. **Summary and confirmation** — review all settings before merging

Pressing Enter at any prompt accepts the default value.

## Output

- The output file is written to the same folder as the script
- Named `{foldername}-multichannel.wav`
- Overwrites any existing file with that name
- Trimmed to the length of the shortest input file
- The channel layout label in the WAV header is assigned automatically by ffmpeg (e.g. `5.1.4` for 10 channels) — the audio data is correct regardless of this label

## License

MIT
