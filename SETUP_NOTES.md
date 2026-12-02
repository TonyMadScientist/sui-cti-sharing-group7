# Group 7 Project Setup Notes

## Group

Group 7 - Specific 3

## Members

- Anthony
- Ronin

## Specific Requirement

Producer Reputation and Dynamic Weighting.

Every time a consumer accesses a CTI object, the producer's reputation score must increase. The collection must rank CTI objects by producer reputation.

## Git Ignore Rules

The `.gitignore` excludes:

- `build/`: generated Sui build files
- `__pycache__/`: Python cache files
- `.venv/`, `venv/`, and `env/`: Python virtual environments
- `.env`: private environment variables and secrets
- `node_modules/`: downloaded Node.js dependencies
- `.vscode/` and `.idea/`: personal editor settings
- `.DS_Store` and `Thumbs.db`: operating-system files

## Files That Must Be Committed

- `Move.toml`
- `Move.lock`
- Files inside `move_package/sources/`
- Front-end source code
- `requirements.txt`, if Python is used
- `package.json` and `package-lock.json`, if Node.js is used
- `README.md`
- `SETUP_NOTES.md`
- Benchmark results and documentation

## Files That Must Not Be Committed

- Wallet recovery phrases
- Private keys
- `.env` files
- Sui `build/` folders
- Python virtual environments
- `node_modules/`

## Handoff Checkpoint

The Move developer must notify the front-end developer when these are complete:

1. CTI object structure
2. CTI collection
3. Manager initialization
4. Producer registration
5. Consumer access function
6. Producer reputation updates
7. CTI ranking
8. All six collection variations
9. Successful package build and publication

The front-end developer should then connect the benchmark script without renaming or removing Move functions.
