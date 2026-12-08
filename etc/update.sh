#!/bin/sh
set -ex

# fetch latest changes
cd ~/data/oscar-website/
git fetch --all --prune
git checkout --force gh-pages
git reset --hard origin/gh-pages

# add webhook secret
cat ~/data/webhook.secret >> .htaccess

# Install the locked gems into vendor/bundle.
bundle config set --local deployment true
bundle install

# use the venv defined in .venv
if [ ! -d ".venv" ]; then
    python3 -m venv .venv
fi
. .venv/bin/activate

# install requirements for the python scripts
python3 -m pip install --upgrade --upgrade-strategy eager -r etc/requirements.txt

# update tutorial information
./etc/update_tutorials.py

# run jekyll
JEKYLL_ENV=production bundle exec jekyll build --config _config.yml,_config_production.yml -d ~/data/http
