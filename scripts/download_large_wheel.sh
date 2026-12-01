#!/usr/bin/env bash
set -euo pipefail

if (( $# != 3 )); then
    echo "Usage: $0 URL OUTPUT EXPECTED_BYTES" >&2
    exit 2
fi

DOWNLOAD_URL="$1"
OUTPUT_PATH="$2"
EXPECTED_BYTES="$3"
CHUNK_BYTES="${RANGE_CHUNK_BYTES:-2097152}"
DOWNLOAD_WORKERS="${RANGE_DOWNLOAD_WORKERS:-6}"

mkdir -p "$(dirname "${OUTPUT_PATH}")"
touch "${OUTPUT_PATH}"

PREFIX_BYTES="$(stat -c '%s' "${OUTPUT_PATH}")"
if (( PREFIX_BYTES > EXPECTED_BYTES )); then
    echo "Existing output is larger than expected: ${PREFIX_BYTES} > ${EXPECTED_BYTES}" >&2
    exit 3
fi
if (( PREFIX_BYTES == EXPECTED_BYTES )); then
    echo "Download already complete: ${OUTPUT_PATH}"
    exit 0
fi

PARTS_DIR="${OUTPUT_PATH}.parts-${PREFIX_BYTES}-${CHUNK_BYTES}"
mkdir -p "${PARTS_DIR}"

download_chunk() {
    local chunk_index="$1"
    local range_start="$2"
    local range_end="$3"
    local expected_part_bytes=$((range_end - range_start + 1))
    local part_path
    local temp_path
    local actual_part_bytes=0

    part_path="${PARTS_DIR}/$(printf '%08d' "${chunk_index}").part"
    temp_path="${part_path}.tmp"
    if [[ -f "${part_path}" ]]; then
        actual_part_bytes="$(stat -c '%s' "${part_path}")"
    fi
    if (( actual_part_bytes == expected_part_bytes )); then
        return 0
    fi

    curl -L --fail --silent --show-error \
        --retry 50 --retry-delay 2 --retry-all-errors \
        --connect-timeout 30 --speed-limit 1024 --speed-time 30 \
        --range "${range_start}-${range_end}" \
        --output "${temp_path}" \
        "${DOWNLOAD_URL}"

    actual_part_bytes="$(stat -c '%s' "${temp_path}")"
    if (( actual_part_bytes != expected_part_bytes )); then
        echo "Chunk ${chunk_index} has ${actual_part_bytes} bytes; expected ${expected_part_bytes}." >&2
        exit 4
    fi
    mv "${temp_path}" "${part_path}"
    echo "Completed chunk ${chunk_index}: ${range_start}-${range_end}"
}

active_jobs=0
chunk_index=0
range_start="${PREFIX_BYTES}"
while (( range_start < EXPECTED_BYTES )); do
    range_end=$((range_start + CHUNK_BYTES - 1))
    if (( range_end >= EXPECTED_BYTES )); then
        range_end=$((EXPECTED_BYTES - 1))
    fi

    download_chunk "${chunk_index}" "${range_start}" "${range_end}" &
    active_jobs=$((active_jobs + 1))
    if (( active_jobs >= DOWNLOAD_WORKERS )); then
        wait -n
        active_jobs=$((active_jobs - 1))
    fi

    chunk_index=$((chunk_index + 1))
    range_start=$((range_end + 1))
done
wait

ASSEMBLED_PATH="${OUTPUT_PATH}.assembled"
cp --reflink=auto "${OUTPUT_PATH}" "${ASSEMBLED_PATH}"
for part_path in "${PARTS_DIR}"/*.part; do
    cat "${part_path}" >> "${ASSEMBLED_PATH}"
done

ASSEMBLED_BYTES="$(stat -c '%s' "${ASSEMBLED_PATH}")"
if (( ASSEMBLED_BYTES != EXPECTED_BYTES )); then
    echo "Assembled file has ${ASSEMBLED_BYTES} bytes; expected ${EXPECTED_BYTES}." >&2
    exit 5
fi

mv "${ASSEMBLED_PATH}" "${OUTPUT_PATH}"
echo "Download complete: ${OUTPUT_PATH} (${ASSEMBLED_BYTES} bytes)"
