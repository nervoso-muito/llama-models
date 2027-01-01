#!/bin/sh
#
# $NetBSD$
#
# Download GGUF models for llama.cpp
#

MODEL_DIR="@PREFIX@/share/llama/models"

usage()
{
	cat <<EOF
Usage: $(basename "$0") [options] [model ...]

Download GGUF models for llama.cpp.

Models:
  qwen      Qwen3-32B Q4_K_M (~19.8GB, single file)
  qwen36    Qwen3.6-27B Q4_K_M (~16.8GB, single file, multimodal)
  gemma     Gemma-4-31B-it Q4_K_M (~19.6GB, single file)
  glm       GLM-5.1 IQ2_KL (~262GB, 7 shards)
  all       Download all models (excluding glm, use 'glm' explicitly)

Options:
  -d DIR    Download directory (default: ${MODEL_DIR})
  -c        Check which models are present (no download)
  -f        Force re-download even if files exist
  -l        List available models
  -h        Show this help

Examples:
  $(basename "$0")           # download qwen + qwen36 + gemma
  $(basename "$0") qwen      # download only Qwen3-32B
  $(basename "$0") qwen36    # download only Qwen3.6-27B
  $(basename "$0") gemma     # download only Gemma 4
  $(basename "$0") glm       # download only GLM-5.1 (~262GB!)
  $(basename "$0") -c        # check status of all models
EOF
	exit 0
}

list_models()
{
	cat <<EOF
Available models:

  qwen    Qwen3-32B Q4_K_M
          Single file, ~19.8GB
          https://huggingface.co/Qwen/Qwen3-32B-GGUF

  qwen36  Qwen3.6-27B Q4_K_M (multimodal: text + vision)
          Single file, ~16.8GB
          Requires mmproj-BF16.gguf (~931MB) for vision
          https://huggingface.co/unsloth/Qwen3.6-27B-GGUF

  gemma   Google Gemma-4-31B-it Q4_K_M
          1 file, ~19.6GB
          https://huggingface.co/bartowski/google_gemma-4-31B-it-GGUF

  glm     Z.ai GLM-5.1 IQ2_KL (754B params, 2.985 BPW)
          7 shards, ~262GB total
          Requires ~280GB RAM for inference
          https://huggingface.co/ubergarm/GLM-5.1-GGUF
EOF
	exit 0
}

check_only=0
force=0

while getopts "d:cflh" opt; do
	case "${opt}" in
	d)	MODEL_DIR="${OPTARG}" ;;
	c)	check_only=1 ;;
	f)	force=1 ;;
	l)	list_models ;;
	h)	usage ;;
	*)	usage ;;
	esac
done
shift $((OPTIND - 1))

# Default: all models (excluding glm due to size)
if [ $# -eq 0 ]; then
	set -- all
fi

# Determine which models to process
do_qwen=0
do_qwen36=0
do_gemma=0
do_glm=0
for arg in "$@"; do
	case "${arg}" in
	qwen)	do_qwen=1 ;;
	qwen36)	do_qwen36=1 ;;
	gemma)	do_gemma=1 ;;
	glm)	do_glm=1 ;;
	all)	do_qwen=1; do_qwen36=1; do_gemma=1 ;;
	*)	echo "Unknown model: ${arg}"; usage ;;
	esac
done

# Find a download tool
if command -v ftp >/dev/null 2>&1; then
	fetch_cmd="ftp -o"
elif command -v curl >/dev/null 2>&1; then
	fetch_cmd="curl -L -o"
elif command -v wget >/dev/null 2>&1; then
	fetch_cmd="wget -O"
else
	echo "ERROR: No download tool found (need ftp, curl, or wget)"
	exit 1
fi

errors=0

# Download a single file, with .part temp and skip-if-exists logic
# Usage: fetch_file <url> <dest_path> <description>
fetch_file()
{
	_url="$1"
	_path="$2"
	_desc="$3"

	if [ -f "${_path}" ] && [ ${force} -eq 0 ]; then
		echo "  ${_desc} - already exists, skipping"
		return 0
	fi

	echo "  ${_desc} - downloading..."
	${fetch_cmd} "${_path}.part" "${_url}"
	if [ $? -eq 0 ]; then
		mv "${_path}.part" "${_path}"
		echo "  ${_desc} - done"
		return 0
	else
		rm -f "${_path}.part"
		echo "  ${_desc} - FAILED"
		errors=$((errors + 1))
		return 1
	fi
}

# Check a single file
# Usage: check_file <path> <label>
check_file()
{
	_path="$1"
	_label="$2"

	if [ -f "${_path}" ]; then
		_size=$(ls -lh "${_path}" | awk '{print $5}')
		echo "  OK      ${_label} (${_size})"
		return 0
	else
		echo "  MISSING ${_label}"
		return 1
	fi
}

######################################################################
# Qwen3-32B Q4_K_M (single file)
######################################################################
qwen_process()
{
	_base_url="https://huggingface.co/Qwen/Qwen3-32B-GGUF/resolve/main"
	_file="Qwen3-32B-Q4_K_M.gguf"
	_path="${MODEL_DIR}/${_file}"
	_url="${_base_url}/${_file}"

	echo "=== Qwen3-32B Q4_K_M (single file, ~19.8GB) ==="

	if [ ${check_only} -eq 1 ]; then
		check_file "${_path}" "${_file}"
	else
		fetch_file "${_url}" "${_path}" "${_file} (~19.8GB)"
	fi
	echo ""
}

######################################################################
# Qwen3.6-27B Q4_K_M (single file + vision projector)
######################################################################
qwen36_process()
{
	_base_url="https://huggingface.co/unsloth/Qwen3.6-27B-GGUF/resolve/main"
	_file="Qwen3.6-27B-Q4_K_M.gguf"
	_mmproj="mmproj-BF16.gguf"
	_path="${MODEL_DIR}/${_file}"
	_url="${_base_url}/${_file}"
	_mmpath="${MODEL_DIR}/${_mmproj}"
	_mmurl="${_base_url}/${_mmproj}"

	echo "=== Qwen3.6-27B Q4_K_M (single file, ~16.8GB) ==="

	if [ ${check_only} -eq 1 ]; then
		check_file "${_path}" "${_file}"
		check_file "${_mmpath}" "${_mmproj} (vision projector)"
	else
		fetch_file "${_url}" "${_path}" "${_file} (~16.8GB)"
		fetch_file "${_mmurl}" "${_mmpath}" "${_mmproj} (~931MB, vision projector)"
	fi
	echo ""
}

######################################################################
# Gemma-4-31B-it Q4_K_M (single file)
######################################################################
gemma_process()
{
	_base_url="https://huggingface.co/bartowski/google_gemma-4-31B-it-GGUF/resolve/main"
	_file="google_gemma-4-31B-it-Q4_K_M.gguf"
	_path="${MODEL_DIR}/${_file}"
	_url="${_base_url}/${_file}"

	echo "=== Gemma-4-31B-it Q4_K_M (single file, ~19.6GB) ==="

	if [ ${check_only} -eq 1 ]; then
		check_file "${_path}" "${_file}"
	else
		fetch_file "${_url}" "${_path}" "${_file} (~19.6GB)"
	fi
	echo ""
}

######################################################################
# GLM-5.1 IQ2_KL (7 shards, ~262GB)
######################################################################
glm_process()
{
	_base_url="https://huggingface.co/ubergarm/GLM-5.1-GGUF/resolve/main/IQ2_KL"
	_model_base="GLM-5.1-IQ2_KL"
	_shards=7
	_missing=0
	_present=0

	echo "=== GLM-5.1 IQ2_KL (7 shards, ~262GB) ==="
	echo "    WARNING: This is a 754B parameter model."
	echo "    Requires ~280GB RAM for inference."
	echo ""

	for i in $(seq 1 ${_shards}); do
		_shard=$(printf "%05d" "$i")
		_total=$(printf "%05d" ${_shards})
		_file="${_model_base}-${_shard}-of-${_total}.gguf"
		_path="${MODEL_DIR}/${_file}"
		_url="${_base_url}/${_file}"

		if [ $i -eq 1 ]; then
			_size="9.4MB"
		elif [ $i -eq 7 ]; then
			_size="~45.3GB"
		else
			_size="~47.2GB"
		fi

		if [ ${check_only} -eq 1 ]; then
			if check_file "${_path}" "${_file}"; then
				_present=$((_present + 1))
			else
				_missing=$((_missing + 1))
			fi
		else
			fetch_file "${_url}" "${_path}" "[${i}/${_shards}] ${_file} (${_size})"
		fi
	done

	if [ ${check_only} -eq 1 ]; then
		echo "  ${_present}/${_shards} shards present, ${_missing} missing."
	fi
	echo ""
}

######################################################################
# Main
######################################################################

mkdir -p "${MODEL_DIR}" || {
	echo "ERROR: Cannot create ${MODEL_DIR}"
	exit 1
}

[ ${do_qwen} -eq 1 ] && qwen_process
[ ${do_qwen36} -eq 1 ] && qwen36_process
[ ${do_gemma} -eq 1 ] && gemma_process
[ ${do_glm} -eq 1 ] && glm_process

if [ ${check_only} -eq 1 ]; then
	echo "Run: llama-fetch-models [model]    to download missing files."
	exit 0
fi

if [ ${errors} -gt 0 ]; then
	echo "WARNING: ${errors} file(s) failed to download."
	echo "Re-run llama-fetch-models to retry."
	exit 1
else
	echo "All requested models downloaded to ${MODEL_DIR}."
	echo ""
	echo "Configure in /etc/rc.conf:"
	echo "  llama_server=YES"
	echo "  llama_server_host=\"0.0.0.0\""
	echo ""
	echo "  # For Qwen3-32B:"
	echo "  llama_server_model=\"${MODEL_DIR}/Qwen3-32B-Q4_K_M.gguf\""
	echo ""
	echo "  # For Qwen3.6-27B (with vision):"
	echo "  llama_server_model=\"${MODEL_DIR}/Qwen3.6-27B-Q4_K_M.gguf\""
	echo "  llama_server_mmproj=\"${MODEL_DIR}/mmproj-BF16.gguf\""
	echo ""
	echo "  # For Gemma 4:"
	echo "  llama_server_model=\"${MODEL_DIR}/google_gemma-4-31B-it-Q4_K_M.gguf\""
	echo ""
	echo "  # For GLM-5.1:"
	echo "  llama_server_model=\"${MODEL_DIR}/GLM-5.1-IQ2_KL-00001-of-00007.gguf\""
	echo ""
	echo "Then: /etc/rc.d/llama_server start"
fi
