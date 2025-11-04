#!/usr/bin/env bash
# Backup selected project code (no datasets) from a server to a local/external disk
# Author: Luis Augusto Eijy Nagai (@eijynagai)
# Version: 3.0 - Enhanced heavy file filtering

set -Eeuo pipefail

########################################
#            CONFIG SECTION            #
########################################

# Server access
SERVER_USER="username"
SERVER_HOST="server"
REMOTE_BASE="/path/to/your/project/files"

# Destination on your laptop
DEST_ROOT="/Volumes/your/nice/ssd/storage"

# Projects to pull
PROJECTS=(
  "project_X"
  "important_directory"
)

# Include patterns (code, configs, workflows)
INCLUDE_PATTERNS=(
  # directories first
  "*/"

  # code & notebooks
  "*.ipynb" "*.py" "*.r" "*.R" "*.Rmd" "*.sh" "*.bash" "*.zsh"
  "*.js" "*.ts" "*.jsx" "*.tsx" "*.go" "*.rs" "*.c" "*.cpp" "*.h" "*.hpp"

  # workflows
  "*.nf" "nextflow.config" "Snakefile" "*.smk" "workflow*" "*.wdl" "*.cwl"

  # envs & deps
  "requirements*.txt" "environment*.yml" "environment*.yaml"
  "renv.lock" "pyproject.toml" "poetry.lock" "Pipfile" "Pipfile.lock"
  "package.json" "package-lock.json" "yarn.lock" "Cargo.toml" "Cargo.lock"
  "go.mod" "go.sum"

  # configs (small text files only)
  "*.yml" "*.yaml" "*.json" "*.toml" "*.cfg" "*.ini" ".env" ".env.*"

  # docs
  "README*" "LICENSE*" "CITATION*" "*.md" "*.rst" "*.txt"

  # build files
  "Dockerfile" "*.dockerfile" ".dockerignore" "Makefile" "CMakeLists.txt"

  # R project
  ".Rprofile" ".Rproj.user/" "*.Rproj"

  # git files (not repo)
  ".gitattributes" ".gitignore"

  # small test files
  "tests/*.py" "test_*.py" "*_test.py"
)

# Exclude patterns - COMPREHENSIVE HEAVY FILE LIST
EXCLUDE_PATTERNS=(
  # === DATA DIRECTORIES ===
  "data/" "Data/" "DATA/" "datasets/" "Datasets/"
  "results/" "Results/" "output/" "outputs/" "Output/"
  "cache/" "Cache/" "tmp/" "temp/" "Temp/" "logs/" "Logs/"
  "raw/" "Raw/" "processed/" "Processed/"
  "downloads/" "Downloads/"

  # === BIOINFORMATICS FILES ===
  # Single-cell data
  "*.h5ad" "*.h5" "*.hdf5" "*.h5seurat" "*.loom"
  "*.rds" "*.rda" "*.rdata" "*.RData"
  
  # Genomics
  "*.bam" "*.bai" "*.cram" "*.crai" "*.sam"
  "*.fastq" "*.fq" "*.fastq.gz" "*.fq.gz"
  "*.vcf" "*.vcf.gz" "*.bcf"
  "*.bed" "*.bed.gz" "*.bedGraph" "*.bigWig" "*.bw"
  "*.gtf" "*.gtf.gz" "*.gff" "*.gff.gz" "*.gff3"
  "*.hic" "*.cool" "*.mcool"
  
  # Sequence databases
  "*.fasta" "*.fa" "*.fna" "*.fasta.gz" "*.fa.gz"
  
  # === TABULAR DATA ===
  "*.csv" "*.tsv" "*.tab" "*.xlsx" "*.xls"
  "*.parquet" "*.feather" "*.arrow"
  "*.dta" "*.sav" "*.sas7bdat"

  # === ARRAY/MATRIX DATA ===
  "*.npy" "*.npz" "*.mat"
  "*.pkl" "*.pickle"

  # === IMAGES & MEDIA ===
  "*.png" "*.jpg" "*.jpeg" "*.tiff" "*.tif" "*.bmp" "*.gif"
  "*.svg" "*.pdf" "*.eps" "*.ps"
  "*.mp4" "*.avi" "*.mov" "*.mkv"
  "*.mp3" "*.wav" "*.flac"

  # === ARCHIVES ===
  "*.zip" "*.tar" "*.tar.gz" "*.tgz" "*.tar.bz2" "*.tbz2"
  "*.gz" "*.bz2" "*.xz" "*.7z" "*.rar"

  # === BUILD & CACHE DIRS ===
  "__pycache__/" ".ipynb_checkpoints/" ".mypy_cache/" 
  ".pytest_cache/" ".ruff_cache/" ".tox/" ".nox/"
  "node_modules/" "dist/" "build/" "target/" "bin/" "obj/"
  ".Rhistory" ".RData" ".renv/" "renv/library/"
  ".nextflow/" "work/" ".snakemake/"
  "htmlcov/" ".coverage" "*.egg-info/"
  
  # === VERSION CONTROL ===
  ".git/" ".dvc/" ".svn/" ".hg/"
  
  # === IDE & SYSTEM ===
  ".vscode/" ".idea/" ".DS_Store" "Thumbs.db"
  "*.swp" "*.swo" "*~" ".*.swp"

  # === MODELS & WEIGHTS ===
  "*.pth" "*.pt" "*.ckpt" "*.safetensors"
  "*.h5" "*.pb" "*.onnx" "*.tflite"
  "*.bin" "*.weights"

  # === LARGE NOTEBOOKS (backup only small ones) ===
  # Note: if you have large output-heavy notebooks, add size filter
)

########################################
#        ENHANCED FUNCTIONS            #
########################################

DRY_RUN=false
PROJECTS_FILE=""
MAX_SIZE_MB=10  # Skip individual files larger than this

log() { echo "[$(date +'%Y-%m-%d %H:%M:%S')] $*"; }

usage() {
  cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Options:
  --dry-run            Show what would be copied without writing files.
  --projects-file FILE Read project names (one per line) from FILE.
  --dest PATH          Destination root (default: $DEST_ROOT)
  --remote-base PATH   Remote base path (default: $REMOTE_BASE)
  --host HOST          Server host (default: $SERVER_HOST)
  --user USER          Server user (default: $SERVER_USER)
  --max-size MB        Skip files larger than MB (default: $MAX_SIZE_MB)
  -h, --help           Show this help.

Examples:
  $(basename "$0") --dry-run
  $(basename "$0") --projects-file projects.txt --max-size 5
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) DRY_RUN=true; shift ;;
    --projects-file) PROJECTS_FILE="$2"; shift 2 ;;
    --dest) DEST_ROOT="$2"; shift 2 ;;
    --remote-base) REMOTE_BASE="$2"; shift 2 ;;
    --host) SERVER_HOST="$2"; shift 2 ;;
    --user) SERVER_USER="$2"; shift 2 ;;
    --max-size) MAX_SIZE_MB="$2"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1"; usage; exit 1 ;;
  esac
done

# Load projects from file if provided
if [[ -n "${PROJECTS_FILE}" ]]; then
  if [[ ! -f "${PROJECTS_FILE}" ]]; then
    echo "Projects file not found: ${PROJECTS_FILE}" >&2
    exit 1
  fi
  mapfile -t PROJECTS < <(grep -v '^\s*$' "${PROJECTS_FILE}")
fi

# Sanity checks
command -v rsync >/dev/null 2>&1 || { echo "rsync not found."; exit 1; }
command -v ssh >/dev/null 2>&1 || { echo "ssh not found."; exit 1; }

# Check destination
mkdir -p "${DEST_ROOT}"
if [[ ! -w "${DEST_ROOT}" ]]; then
  echo "Destination not writable: ${DEST_ROOT}" >&2
  exit 1
fi

# Check SSH connectivity
if ! ssh -o BatchMode=yes -o ConnectTimeout=10 "${SERVER_USER}@${SERVER_HOST}" "echo ok" >/dev/null 2>&1; then
  echo "SSH connection failed to ${SERVER_USER}@${SERVER_HOST}. Check VPN/keys." >&2
  exit 1
fi

# Prepare timestamped run folder
STAMP="$(date +'%Y-%m-%d_%H%M%S')"
RUN_DIR="${DEST_ROOT}/${STAMP}"
mkdir -p "${RUN_DIR}"
LOG_FILE="${RUN_DIR}/backup.log"

# Update 'latest' symlink
ln -sfn "${RUN_DIR}" "${DEST_ROOT}/latest"

{
  log "Starting backup run (v3.0)"
  log "Server: ${SERVER_USER}@${SERVER_HOST}"
  log "Remote base: ${REMOTE_BASE}"
  log "Destination: ${RUN_DIR}"
  log "Dry run: ${DRY_RUN}"
  log "Max file size: ${MAX_SIZE_MB}MB"
  log "Projects (${#PROJECTS[@]}): ${PROJECTS[*]}"

  # Build rsync filters
  RSYNC_FILTERS=()
  
  # Size limit
  RSYNC_FILTERS+=( "--max-size=${MAX_SIZE_MB}m" )
  
  # Includes
  for pat in "${INCLUDE_PATTERNS[@]}"; do
    RSYNC_FILTERS+=( "--include=${pat}" )
  done
  
  # Exclude everything else first
  RSYNC_FILTERS+=( "--exclude=*" )
  
  # Strong excludes
  for pat in "${EXCLUDE_PATTERNS[@]}"; do
    RSYNC_FILTERS+=( "--exclude=${pat}" )
  done

  # Base rsync flags (compatible with macOS built-in rsync)
  RSYNC_FLAGS=(
    -avz                        # archive, verbose, compress
    --partial                   # keep partial transfers
    --progress                  # progress info
    --delete-excluded           # remove excluded files from dest
    -e                          # specify remote shell
    ssh
  )
  $DRY_RUN && RSYNC_FLAGS+=(-n) || true

  # Sync each project
  for project in "${PROJECTS[@]}"; do
    log "==== Project: ${project} ===="
    mkdir -p "${RUN_DIR}/${project}"

    REMOTE_PATH="${REMOTE_BASE}/${project}/"

    if rsync "${RSYNC_FLAGS[@]}" \
      "${RSYNC_FILTERS[@]}" \
      "${SERVER_USER}@${SERVER_HOST}:${REMOTE_PATH}" \
      "${RUN_DIR}/${project}/"; then
      PROJECT_SIZE=$(du -sh "${RUN_DIR}/${project}" 2>/dev/null | cut -f1 || echo "?")
      log "✓ Completed: ${project} (${PROJECT_SIZE})"
    else
      log "✗ Failed: ${project} (exit code: $?)"
    fi
  done

  log "All projects processed."
  log "Calculating total backup size (this may take a moment)..."
  TOTAL_SIZE=$(du -shc "${RUN_DIR}"/* 2>/dev/null | tail -1 | cut -f1 || echo "unknown")
  log "Total backup size: ${TOTAL_SIZE}"
  
} | tee -a "${LOG_FILE}"

log "Log saved to: ${LOG_FILE}"
log "Output folder: ${RUN_DIR}"
log "Latest symlink: ${DEST_ROOT}/latest"
