# make-multichannel

A bash script that combines numbered WAV files into a single multichannel WAV file using ffmpeg. Useful for creating multichannel deliverables from individual mono or multi-channel stems — for example, assembling Dolby Atmos beds from per-channel exports.

## Requirements

- macOS (or any system with bash)
- [ffmpeg](https://ffmpeg.org) installed (`brew install ffmpeg`)

## Quick start

The script can live in a parent folder and target subfolders, or be placed directly alongside the audio files.

```bash
# Interactive mode — guided menu
bash make-multichannel.sh

# Target a subfolder from the parent
bash make-multichannel.sh my-session -c 2

# Run from inside the folder with the files
cd my-session
bash ../make-multichannel.sh -c 2
```

With no arguments, an interactive menu guides you through all settings — including a list of available subfolders. Press Enter at each step to accept the default.

## CLI usage

```bash
bash make-multichannel.sh [target_folder] [-r sample_rate] [-b bit_depth] [-c channels_per_file] [-p prefix] [-f file_list] [-h]
```

| Argument | Default | Description |
|----------|---------|-------------|
| `target_folder` | current directory | Subfolder containing the WAV files |

| Flag | Default | Description |
|------|---------|-------------|
| `-r` | `48000` | Sample rate (e.g. 44100, 48000, 96000) |
| `-b` | `pcm_s24le` | Output bit depth / codec |
| `-c` | `1` | Number of channels in each input file |
| `-p` | auto-detected | Filename prefix before the channel numbers |
| `-f` | — | Comma-separated list of custom input filenames |
| `-h` | — | Show help |

When any flag or target folder is provided, the script runs directly without the interactive menu.

### Examples

```bash
# Interactive mode with folder selection menu
bash make-multichannel.sh

# Target a subfolder, mono files, default format
bash make-multichannel.sh my-session

# Target a subfolder, stereo files
bash make-multichannel.sh atmos-bed -c 2

# Prefixed stereo files (john 1-2.wav, john 3-4.wav ...)
bash make-multichannel.sh atmos-bed -c 2 -p "john "

# Prefix is auto-detected if only one match exists
bash make-multichannel.sh atmos-bed -c 2

# Stereo files in current directory, 96kHz 32-bit float
bash make-multichannel.sh -c 2 -r 96000 -b pcm_f32le

# 6-channel files in a subfolder
bash make-multichannel.sh stems -c 6

# Custom file list with stereo inputs
bash make-multichannel.sh my-session -c 2 -f "drums.wav,bass.wav,keys.wav,vox.wav"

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

### Filename prefix

Files can have a prefix before the channel numbers. The script auto-detects the prefix when there is exactly one match for the first expected file. Use `-p` to set it explicitly.

| `-c` | `-p` | Expected files |
|------|------|----------------|
| `2` | `"john "` | `john 1-2.wav`, `john 3-4.wav` ... |
| `1` | `"track_"` | `track_1.wav`, `track_2.wav` ... |
| `6` | `"Session "` | `Session 1-6.wav`, `Session 7-12.wav` ... |

If multiple files match the first-channel pattern (ambiguous prefix), the script lists the matches and asks you to specify `-p`.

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

1. **Target folder** — lists available subfolders, current directory, "All subfolders" batch mode, or manual path entry. Skipped automatically if no subfolders exist (assumes the script is alongside the files).
2. **Sample rate** — choose from 44100, 48000, 96000, or enter a custom value
3. **Bit depth** — choose from 16-bit int, 24-bit int, 32-bit int, 32-bit float, or 64-bit float
4. **Channels per file** — mono, stereo, or a custom channel count
5. **Input mode** — numbered files or custom file list
6. **Filename prefix** — auto-detected and confirmed, or entered manually
7. **Summary and confirmation** — review all settings before merging

### Batch mode (All subfolders)

When you select "All subfolders" in the target folder menu, the script applies the same settings to every subfolder in one go:

1. You configure sample rate, bit depth, and channels per file **once**
2. The script processes each subfolder automatically — prefix is auto-detected per folder and the per-folder confirmation is skipped
3. A final report shows how many folders succeeded and lists any that failed (no matching files or ffmpeg error)

Pressing Enter at any prompt accepts the default value.

## Output

- The output file is written to the target folder
- Named `{foldername}-multichannel.wav`
- Overwrites any existing file with that name
- Trimmed to the length of the shortest input file
- The channel layout label in the WAV header is assigned automatically by ffmpeg (e.g. `5.1.4` for 10 channels) — the audio data is correct regardless of this label

## License

MIT
