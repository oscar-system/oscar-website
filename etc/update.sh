#!/bin/sh
set -ex

# fetch latest changes
cd ~/data/oscar-website/
git fetch --all --prune
git checkout --force gh-pages
git reset --hard origin/gh-pages

# add webhook secret
cat ~/data/webhook.secret >> .htaccess

# install gems; Gemfile.lock is untracked, so resolve afresh like CI
bundle config set --local path 'vendor/bundle'
bundle update --all

# use the venv defined in .venv
if [ ! -d ".venv" ]; then
    python3 -m venv .venv
fi
. .venv/bin/activate

# install requirements for the python scripts
OUTDATED_PACKAGES_LIST=$(pip list --outdated --format json | jq -r '.[].name')
if [ -n "$OUTDATED_PACKAGES_LIST" ]
then
    python3 -m pip install --upgrade $OUTDATED_PACKAGES_LIST
fi
python3 -m pip install --upgrade -r etc/requirements.txt

# update tutorial information
./etc/update_tutorials.py

# run jekyll
JEKYLL_ENV=production bundle exec jekyll build --config _config.yml,_config_production.yml -d ~/data/http
