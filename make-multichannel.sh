#!/bin/bash

# ============================================================
# make-multichannel.sh
# Combines numbered WAV files into a single multichannel WAV.
#
# Usage:
#   bash make-multichannel.sh                              (interactive)
#   bash make-multichannel.sh my-session -c 2              (target folder)
#   bash make-multichannel.sh -r 48000 -b pcm_s24le -c 2  (current dir)
#   bash make-multichannel.sh -c 1 -f "kick.wav,snare.wav"
# ============================================================

# --- Defaults ---
SAMPLE_RATE=48000
BIT_DEPTH=pcm_s24le
CHANNELS_PER_FILE=1
CUSTOM_FILES=""
TARGET_DIR=""

# === Helper functions =====================================================

usage() {
    echo "Usage: bash $(basename "$0") [target_folder] [-r sample_rate] [-b bit_depth] [-c channels_per_file] [-f file1.wav,file2.wav,...]"
    echo ""
    echo "Arguments:"
    echo "  target_folder  Subfolder containing WAV files (default: current directory)"
    echo ""
    echo "Options:"
    echo "  -r  Sample rate (default: 48000)"
    echo "  -b  Bit depth codec (default: pcm_s24le)"
    echo "      pcm_s16le = 16-bit int | pcm_s24le = 24-bit int"
    echo "      pcm_s32le = 32-bit int | pcm_f32le = 32-bit float | pcm_f64le = 64-bit float"
    echo "  -c  Channels per input file (default: 1)"
    echo "  -f  Comma-separated list of input files (overrides numbered naming)"
    echo "  -h  Show this help"
    echo ""
    echo "With no arguments, an interactive menu is shown."
    exit 0
}

# Set TARGET_DIR and derive OUTPUT path.
set_target() {
    local dir="$1"
    if [ ! -d "$dir" ]; then
        echo "Error: Directory not found: $dir"
        exit 1
    fi
    TARGET_DIR="$(cd "$dir" && pwd)"
    local folder_name
    folder_name="$(basename "$TARGET_DIR")"
    OUTPUT="$TARGET_DIR/${folder_name}-multichannel.wav"
}

# Generate numbered filenames based on channels per file.
# Keeps incrementing until a file is not found.
discover_files() {
    local cpf=$1
    FILES=()
    local start=1
    while true; do
        local end=$((start + cpf - 1))
        if [ "$cpf" -eq 1 ]; then
            local name="${start}.wav"
        else
            local name="${start}-${end}.wav"
        fi
        local path="$TARGET_DIR/$name"
        if [ -f "$path" ]; then
            FILES+=("$path")
            start=$((end + 1))
        else
            break
        fi
    done
}

# Parse a comma-separated file list and resolve paths.
parse_custom_files() {
    local input="$1"
    FILES=()
    IFS=',' read -ra NAMES <<< "$input"
    local missing=0
    for name in "${NAMES[@]}"; do
        name="$(echo "$name" | xargs)"  # trim whitespace
        local path="$TARGET_DIR/$name"
        if [ -f "$path" ]; then
            FILES+=("$path")
        else
            echo "Error: File not found: $name"
            missing=1
        fi
    done
    if [ "$missing" -eq 1 ]; then
        echo "Aborting."
        exit 1
    fi
}

# Print file list summary.
print_files() {
    echo "Found ${#FILES[@]} file(s):"
    for f in "${FILES[@]}"; do echo "  $(basename "$f")"; done
}

# Prompt with a default value. Returns the user's input or the default.
prompt_default() {
    local prompt="$1"
    local default="$2"
    read -r -p "$prompt [$default]: " input
    echo "${input:-$default}"
}

# === Interactive menu =====================================================

interactive_menu() {
    echo "=== Make Multichannel ==="
    echo ""

    # Target folder selection
    local cwd
    cwd="$(pwd)"
    local subdirs=()
    while IFS= read -r -d '' d; do
        subdirs+=("$d")
    done < <(find "$cwd" -mindepth 1 -maxdepth 1 -type d ! -name '.*' -print0 | sort -z)

    if [ ${#subdirs[@]} -eq 0 ]; then
        # No subfolders — use current directory
        set_target "$cwd"
    else
        echo "Target folder"
        echo "   [1] . (current directory)"
        local idx=2
        for d in "${subdirs[@]}"; do
            echo "   [$idx] $(basename "$d")/"
            idx=$((idx + 1))
        done
        echo "   [$idx] Enter path manually"
        local folder_choice
        folder_choice=$(prompt_default "   Select" "1")

        if [ "$folder_choice" = "1" ]; then
            set_target "$cwd"
        elif [ "$folder_choice" = "$idx" ]; then
            local manual_path
            manual_path=$(prompt_default "   Enter path" ".")
            set_target "$manual_path"
        elif [ "$folder_choice" -ge 2 ] 2>/dev/null && [ "$folder_choice" -lt "$idx" ] 2>/dev/null; then
            set_target "${subdirs[$((folder_choice - 2))]}"
        else
            set_target "$cwd"
        fi
        echo ""
    fi

    echo "Target: $TARGET_DIR"
    echo ""

    # 1) Sample Rate
    echo "1) Sample Rate"
    echo "   [1] 44100"
    echo "   [2] 48000 (default)"
    echo "   [3] 96000"
    echo "   [4] Custom"
    local sr_choice
    sr_choice=$(prompt_default "   Select" "2")
    case "$sr_choice" in
        1) SAMPLE_RATE=44100 ;;
        2) SAMPLE_RATE=48000 ;;
        3) SAMPLE_RATE=96000 ;;
        4) SAMPLE_RATE=$(prompt_default "   Enter sample rate" "48000") ;;
        *) SAMPLE_RATE=48000 ;;
    esac
    echo ""

    # 2) Bit Depth
    echo "2) Bit Depth"
    echo "   [1] 16-bit integer (pcm_s16le)"
    echo "   [2] 24-bit integer (pcm_s24le) (default)"
    echo "   [3] 32-bit integer (pcm_s32le)"
    echo "   [4] 32-bit float (pcm_f32le)"
    echo "   [5] 64-bit float (pcm_f64le)"
    local bd_choice
    bd_choice=$(prompt_default "   Select" "2")
    case "$bd_choice" in
        1) BIT_DEPTH=pcm_s16le ;;
        2) BIT_DEPTH=pcm_s24le ;;
        3) BIT_DEPTH=pcm_s32le ;;
        4) BIT_DEPTH=pcm_f32le ;;
        5) BIT_DEPTH=pcm_f64le ;;
        *) BIT_DEPTH=pcm_s24le ;;
    esac
    echo ""

    # 3) Input Mode
    echo "3) Input Mode"
    echo "   [1] Numbered files (default)"
    echo "   [2] Custom file list"
    local mode_choice
    mode_choice=$(prompt_default "   Select" "1")
    echo ""

    if [ "$mode_choice" = "2" ]; then
        # Custom file list
        read -r -p "   Enter filenames (comma-separated): " CUSTOM_FILES
        echo ""

        # Channels per file
        echo "   Channels per file"
        echo "   [1] 1 - mono (default)"
        echo "   [2] 2 - stereo"
        echo "   [3] Custom"
        local cpf_choice
        cpf_choice=$(prompt_default "   Select" "1")
        case "$cpf_choice" in
            1) CHANNELS_PER_FILE=1 ;;
            2) CHANNELS_PER_FILE=2 ;;
            3) CHANNELS_PER_FILE=$(prompt_default "   Enter channels per file" "1") ;;
            *) CHANNELS_PER_FILE=1 ;;
        esac
        echo ""

        parse_custom_files "$CUSTOM_FILES"
    else
        # Numbered files
        echo "   Channels per file"
        echo "   [1] 1 - mono (default)"
        echo "   [2] 2 - stereo"
        echo "   [3] Custom"
        local cpf_choice
        cpf_choice=$(prompt_default "   Select" "1")
        case "$cpf_choice" in
            1) CHANNELS_PER_FILE=1 ;;
            2) CHANNELS_PER_FILE=2 ;;
            3) CHANNELS_PER_FILE=$(prompt_default "   Enter channels per file" "1") ;;
            *) CHANNELS_PER_FILE=1 ;;
        esac
        echo ""

        discover_files "$CHANNELS_PER_FILE"
    fi

    if [ ${#FILES[@]} -eq 0 ]; then
        echo "Error: No matching files found in $TARGET_DIR"
        exit 1
    fi

    # Summary
    local total_channels=$(( ${#FILES[@]} * CHANNELS_PER_FILE ))
    echo "--- Summary ---"
    print_files
    echo "Output:   $(basename "$OUTPUT")"
    echo "Format:   $BIT_DEPTH @ ${SAMPLE_RATE}Hz"
    echo "Channels: ${#FILES[@]} files x $CHANNELS_PER_FILE ch = ${total_channels}ch output"
    echo ""

    local confirm
    confirm=$(prompt_default "Start merge? [Y/n]" "Y")
    if [[ "$confirm" =~ ^[Nn] ]]; then
        echo "Cancelled."
        exit 0
    fi
    echo ""
}

# === Argument parsing =====================================================

if [ $# -eq 0 ]; then
    interactive_menu
else
    # Check if first argument is a target folder (not a flag)
    if [[ "$1" != -* ]]; then
        set_target "$1"
        shift
    fi

    while getopts "r:b:c:f:h" opt; do
        case "$opt" in
            r) SAMPLE_RATE="$OPTARG" ;;
            b) BIT_DEPTH="$OPTARG" ;;
            c) CHANNELS_PER_FILE="$OPTARG" ;;
            f) CUSTOM_FILES="$OPTARG" ;;
            h) usage ;;
            *) usage ;;
        esac
    done

    # Default to current directory if no target was set
    if [ -z "$TARGET_DIR" ]; then
        set_target "$(pwd)"
    fi

    # Discover files
    if [ -n "$CUSTOM_FILES" ]; then
        parse_custom_files "$CUSTOM_FILES"
    else
        discover_files "$CHANNELS_PER_FILE"
    fi

    if [ ${#FILES[@]} -eq 0 ]; then
        echo "Error: No matching files found in $TARGET_DIR"
        exit 1
    fi

    local_total=$(( ${#FILES[@]} * CHANNELS_PER_FILE ))
    print_files
    echo "Output:   $(basename "$OUTPUT")"
    echo "Format:   $BIT_DEPTH @ ${SAMPLE_RATE}Hz"
    echo "Channels: ${#FILES[@]} files x $CHANNELS_PER_FILE ch = ${local_total}ch output"
    echo ""
fi

# === Build and run ffmpeg =================================================

NUM_FILES=${#FILES[@]}
INPUTS=()
FILTER_INPUTS=""
for i in "${!FILES[@]}"; do
    INPUTS+=(-i "${FILES[$i]}")
    FILTER_INPUTS+="[${i}:a]"
done

FILTER_COMPLEX="${FILTER_INPUTS}amerge=inputs=${NUM_FILES}[aout]"

ffmpeg -y "${INPUTS[@]}" \
    -filter_complex "$FILTER_COMPLEX" \
    -map "[aout]" \
    -c:a "$BIT_DEPTH" \
    -ar "$SAMPLE_RATE" \
    "$OUTPUT"

if [ $? -eq 0 ]; then
    echo ""
    echo "Done: $OUTPUT"
else
    echo ""
    echo "ffmpeg failed."
    exit 1
fi
