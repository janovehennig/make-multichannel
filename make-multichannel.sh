#!/bin/bash

# ============================================================
# make-multichannel.sh
# Combines numbered WAV files into a single multichannel WAV.
#
# Usage:
#   bash make-multichannel.sh                              (interactive)
#   bash make-multichannel.sh my-session -c 2              (target folder)
#   bash make-multichannel.sh -c 2 -p "john "             (with prefix)
#   bash make-multichannel.sh -c 1 -f "kick.wav,snare.wav"
# ============================================================

# --- Defaults ---
SAMPLE_RATE=48000
BIT_DEPTH=pcm_s24le
CHANNELS_PER_FILE=1
CUSTOM_FILES=""
TARGET_DIR=""
PREFIX=""
PREFIX_SET=0  # tracks whether -p was explicitly provided

# === Helper functions =====================================================

usage() {
    echo "Usage: bash $(basename "$0") [target_folder] [-r sample_rate] [-b bit_depth] [-c channels_per_file] [-p prefix] [-f file1.wav,file2.wav,...]"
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
    echo "  -p  Filename prefix (auto-detected if omitted)"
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

# Build the expected filename for a given start channel and channels per file.
build_filename() {
    local prefix="$1"
    local cpf=$2
    local start=$3
    local end=$((start + cpf - 1))
    if [ "$cpf" -eq 1 ]; then
        echo "${prefix}${start}.wav"
    else
        echo "${prefix}${start}-${end}.wav"
    fi
}

# Auto-detect prefix by searching for files matching *{first_channel_pattern}.wav
# Returns the prefix via stdout. If ambiguous, lists matches and exits.
detect_prefix() {
    local cpf=$1
    local pattern
    if [ "$cpf" -eq 1 ]; then
        pattern="*1.wav"
    else
        pattern="*1-${cpf}.wav"
    fi

    local matches=()
    while IFS= read -r -d '' f; do
        matches+=("$f")
    done < <(find "$TARGET_DIR" -maxdepth 1 -name "$pattern" -print0 2>/dev/null)

    if [ ${#matches[@]} -eq 0 ]; then
        echo ""
        return
    fi

    if [ ${#matches[@]} -eq 1 ]; then
        local basename_match
        basename_match="$(basename "${matches[0]}")"
        # Strip the channel suffix to get the prefix
        if [ "$cpf" -eq 1 ]; then
            echo "${basename_match%1.wav}"
        else
            echo "${basename_match%1-${cpf}.wav}"
        fi
        return
    fi

    # Multiple matches — ambiguous
    echo "Multiple files match the expected first-channel pattern:" >&2
    for m in "${matches[@]}"; do
        echo "  $(basename "$m")" >&2
    done
    echo "" >&2
    echo "Use -p to specify which prefix to use, e.g.:" >&2
    local example_base
    example_base="$(basename "${matches[0]}")"
    if [ "$cpf" -eq 1 ]; then
        echo "  -p \"${example_base%1.wav}\"" >&2
    else
        echo "  -p \"${example_base%1-${cpf}.wav}\"" >&2
    fi
    exit 1
}

# Generate numbered filenames based on channels per file and prefix.
# Keeps incrementing until a file is not found.
discover_files() {
    local cpf=$1
    local pfx="$2"
    FILES=()
    local start=1
    while true; do
        local name
        name="$(build_filename "$pfx" "$cpf" "$start")"
        local path="$TARGET_DIR/$name"
        if [ -f "$path" ]; then
            FILES+=("$path")
            start=$((start + cpf))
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

# Prompt for sample rate, bit depth, and channels per file.
# Sets globals: SAMPLE_RATE, BIT_DEPTH, CHANNELS_PER_FILE
prompt_settings() {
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

    # 3) Channels per file
    echo "3) Channels per file"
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
}

# Process all subfolders with shared settings.
batch_all_subfolders() {
    local cwd="$1"
    shift
    local subdirs=("$@")

    prompt_settings

    echo "--- Batch processing ${#subdirs[@]} subfolder(s) ---"
    echo "Format: $BIT_DEPTH @ ${SAMPLE_RATE}Hz | $CHANNELS_PER_FILE ch/file"
    echo ""

    local success_count=0
    local failed_folders=()
    local failed_reasons=()

    for d in "${subdirs[@]}"; do
        local folder_name
        folder_name="$(basename "$d")"

        # Reset per-folder state
        TARGET_DIR=""
        PREFIX=""
        FILES=()

        set_target "$d"

        # Auto-detect prefix for this folder (suppress ambiguity exit)
        PREFIX="$(detect_prefix "$CHANNELS_PER_FILE" 2>/dev/null)" || true
        discover_files "$CHANNELS_PER_FILE" "$PREFIX"

        if [ ${#FILES[@]} -eq 0 ]; then
            echo "[$folder_name] Skipped — no matching files"
            failed_folders+=("$folder_name")
            failed_reasons+=("no matching files found")
            continue
        fi

        local total_channels=$(( ${#FILES[@]} * CHANNELS_PER_FILE ))
        echo "[$folder_name] Merging ${#FILES[@]} files -> ${total_channels}ch ..."

        run_merge
        if [ $? -eq 0 ]; then
            success_count=$((success_count + 1))
        else
            failed_folders+=("$folder_name")
            failed_reasons+=("ffmpeg failed")
        fi
    done

    # Final report
    echo ""
    echo "=== Batch complete ==="
    echo "Succeeded: $success_count / ${#subdirs[@]}"

    if [ ${#failed_folders[@]} -gt 0 ]; then
        echo ""
        echo "Failed folders:"
        for i in "${!failed_folders[@]}"; do
            echo "  - ${failed_folders[$i]} (${failed_reasons[$i]})"
        done
    fi
    echo ""
}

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
        local all_idx=$idx
        idx=$((idx + 1))
        echo "   [$all_idx] All subfolders"
        echo "   [$idx] Enter path manually"
        echo "   [x] Exit"
        local folder_choice
        folder_choice=$(prompt_default "   Select" "1")

        if [[ "$folder_choice" =~ ^[Xx]$ ]]; then
            echo "Bye!"
            exit 0
        elif [ "$folder_choice" = "$all_idx" ]; then
            echo ""
            batch_all_subfolders "$cwd" "${subdirs[@]}"
            return 1  # signal caller to skip run_merge
        elif [ "$folder_choice" = "1" ]; then
            set_target "$cwd"
        elif [ "$folder_choice" = "$idx" ]; then
            local manual_path
            manual_path=$(prompt_default "   Enter path" ".")
            set_target "$manual_path"
        elif [ "$folder_choice" -ge 2 ] 2>/dev/null && [ "$folder_choice" -lt "$all_idx" ] 2>/dev/null; then
            set_target "${subdirs[$((folder_choice - 2))]}"
        else
            set_target "$cwd"
        fi
        echo ""
    fi

    echo "Target: $TARGET_DIR"
    echo ""

    prompt_settings

    # Input Mode
    echo "4) Input Mode"
    echo "   [1] Numbered files (default)"
    echo "   [2] Custom file list"
    local mode_choice
    mode_choice=$(prompt_default "   Select" "1")
    echo ""

    if [ "$mode_choice" = "2" ]; then
        # Custom file list
        read -r -p "   Enter filenames (comma-separated): " CUSTOM_FILES
        echo ""
        parse_custom_files "$CUSTOM_FILES"
    else
        # Auto-detect prefix
        PREFIX="$(detect_prefix "$CHANNELS_PER_FILE")"
        if [ -n "$PREFIX" ]; then
            echo "   Detected filename prefix: \"$PREFIX\""
            local use_prefix
            use_prefix=$(prompt_default "   Use this prefix? [Y/n]" "Y")
            if [[ "$use_prefix" =~ ^[Nn] ]]; then
                read -r -p "   Enter prefix (or leave empty for none): " PREFIX
            fi
        else
            # No prefix detected — ask if they want to set one
            read -r -p "   Filename prefix (leave empty for none): " PREFIX
        fi
        echo ""

        discover_files "$CHANNELS_PER_FILE" "$PREFIX"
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

run_merge() {
    # === Build and run ffmpeg =================================================

    local NUM_FILES=${#FILES[@]}
    local INPUTS=()
    local FILTER_INPUTS=""
    for i in "${!FILES[@]}"; do
        INPUTS+=(-i "${FILES[$i]}")
        FILTER_INPUTS+="[${i}:a]"
    done

    local FILTER_COMPLEX="${FILTER_INPUTS}amerge=inputs=${NUM_FILES}[aout]"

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
    fi
}

if [ $# -eq 0 ]; then
    while true; do
        # Reset state for each iteration
        SAMPLE_RATE=48000
        BIT_DEPTH=pcm_s24le
        CHANNELS_PER_FILE=1
        CUSTOM_FILES=""
        TARGET_DIR=""
        PREFIX=""
        FILES=()

        interactive_menu
        if [ $? -eq 0 ]; then
            run_merge
        fi
        echo ""
    done
else
    # Check if first argument is a target folder (not a flag)
    if [[ "$1" != -* ]]; then
        set_target "$1"
        shift
    fi

    while getopts "r:b:c:f:p:h" opt; do
        case "$opt" in
            r) SAMPLE_RATE="$OPTARG" ;;
            b) BIT_DEPTH="$OPTARG" ;;
            c) CHANNELS_PER_FILE="$OPTARG" ;;
            f) CUSTOM_FILES="$OPTARG" ;;
            p) PREFIX="$OPTARG"; PREFIX_SET=1 ;;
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
        # Auto-detect prefix if not explicitly set
        if [ "$PREFIX_SET" -eq 0 ]; then
            PREFIX="$(detect_prefix "$CHANNELS_PER_FILE")"
        fi
        if [ -n "$PREFIX" ]; then
            echo "Using prefix: \"$PREFIX\""
        fi
        discover_files "$CHANNELS_PER_FILE" "$PREFIX"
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
    run_merge
    if [ $? -ne 0 ]; then
        exit 1
    fi
fi
