# make-multichannel.sh

Combines numbered WAV files in the same folder into a single multichannel WAV file.

## Requirements

- macOS with [ffmpeg](https://ffmpeg.org) installed (`brew install ffmpeg`)

## Usage

### Interactive mode (no arguments)

```bash
bash make-multichannel.sh
```

A step-by-step menu lets you select a target folder, sample rate, bit depth, input mode, and channels per file. Press Enter at each prompt to accept the default.

### CLI mode (with flags)

```bash
bash make-multichannel.sh [target_folder] [-r sample_rate] [-b bit_depth] [-c channels_per_file] [-f file_list]
```

| Argument | Default | Description |
|----------|---------|-------------|
| `target_folder` | current directory | Subfolder containing the WAV files |

| Flag | Default | Description |
|------|---------|-------------|
| `-r` | `48000` | Sample rate (e.g. 44100, 48000, 96000) |
| `-b` | `pcm_s24le` | Bit depth codec (see table below) |
| `-c` | `1` | Channels per input file |
| `-f` | — | Comma-separated list of input files |
| `-h` | — | Show help |

All flags are optional. When any flag or target folder is provided, the script runs directly without the interactive menu.

### Examples

```bash
# Target a subfolder, stereo files
bash make-multichannel.sh atmos-bed -c 2

# Mono files in current directory, default format
bash make-multichannel.sh -c 1

# 6-channel files in a subfolder, 96kHz 32-bit float
bash make-multichannel.sh stems -c 6 -r 96000 -b pcm_f32le

# Custom file list, stereo files
bash make-multichannel.sh my-session -c 2 -f "drums.wav,bass.wav,keys.wav,vox.wav"
```

## File naming convention

The `-c` flag determines which filenames the script looks for:

| `-c` value | Files expected |
|---|---|
| 1 | `1.wav`, `2.wav`, `3.wav` ... |
| 2 | `1-2.wav`, `3-4.wav`, `5-6.wav` ... |
| 5 | `1-5.wav`, `6-10.wav`, `11-15.wav` ... |
| 6 | `1-6.wav`, `7-12.wav`, `13-18.wav` ... |
| 12 | `1-12.wav`, `13-24.wav` ... |

The script increments until the next expected file is not found, then merges whatever it collected.

When using `-f`, filenames can be anything — they are merged in the order listed.

## Bit depth options (`-b`)

| Value | Format |
|---|---|
| `pcm_s16le` | 16-bit integer |
| `pcm_s24le` | 24-bit integer |
| `pcm_s32le` | 32-bit integer |
| `pcm_f32le` | 32-bit float |
| `pcm_f64le` | 64-bit float |

## Output

- Written to the target folder, named `{foldername}-multichannel.wav`
- Overwrites any existing file with that name
- Trimmed to the length of the **shortest** input file
- Channel layout label is assigned automatically by ffmpeg

## Notes

- All source files for a given `-c` value must have exactly that many channels
- The channel layout label in the file header is assigned automatically by ffmpeg (e.g. `5.1.4` for 10 channels). The audio data is correct regardless of this label
