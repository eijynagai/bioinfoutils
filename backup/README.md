# Server-to-Local Project Backup Script

**Safely back up selected project code** (excluding large datasets and generated results) from a remote server to a local or external disk.

---

### Features

- Uses `rsync` and `ssh` for efficient, incremental transfer  
- Automatically **filters out heavy files** (e.g., `.bam`, `.fastq`, `.csv`, `.h5ad`, media, archives)  
- Includes only lightweight and relevant files such as code, workflows, configs, and docs  
- Supports:
  - Dry-run mode (`--dry-run`)  
  - Custom project lists via text file  
  - Max file size limits  
  - Timestamped output directories with `latest` symlink  
  - Detailed log file per backup  

---

###  Usage

```bash
./backup_projects.sh [OPTIONS]
