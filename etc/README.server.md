# Technical info about the web server setup

This document describes how the OSCAR website hosting is set up, to help
people who need to troubleshoot it or migrate it to a new host.

## Where it is hosted

The server can be reached via SSH:

    ssh www-mathe-oscar@www-admin13.rz.rptu.de

The website is update from a git clone of the website repository at

    ~/data/oscar-website

This clone is owned by user `www-mathe-oscar` and group `www-mathe-oscar`. If anything goes
wrong with these permissions, they can be fixed via

    chown -R www-mathe-oscar:www-mathe-oscar ~/data/oscar-website

## Automatic updates via webhook

Whenever a change is pushed to the `gh-pages` branch of the website
repository, GitHub activates a webhook we provide via `webhook.php` at
<https://www.oscar-system.org/webhook.php>.

The crucial bit is at the end of this .php file, where an empty file
`~/data/oscar-website.trigger` is created. This is detected by a
systemd unit `~/.config/systemd/user/oscar-website.path` (a copy of this file is
in the `etc` directory of the website repository).

This then triggers `~/.config/systemd/user/oscar-website.service`
(a copy of this file is in the `etc` directory of the website repository).

This finally executes `etc/update.sh`, which runs jekyll.


For authentication, we set a secret token in `~/data/webhook.secret`
which looks like this:

    SetEnv GITHUB_WEBHOOK_SECRET "MY_SECRET"

with the actual secret key taking the place of `MY_SECRET`. The same value
must be entered in the GitHub settings at
<https://github.com/oscar-system/oscar-website/settings/hooks>.


## Automatic daily rebuilds

We also rebuild the website every day at around 3 AM. This fetches the latest
testing status of the Tutorials by running the script `update_tutorials.py`. We
do this via systemd timers, and the `oscar-website.timer` file in the `etc`
directory.

## Github API

The Python scripts in `etc/` use the Github API, and require an API key for
authentication. This API key is fetched at runtime from the environment
variable `API_KEY`. This variable is set in the unit file at
`~/.config/systemd/user/oscar-website.service`.

These API keys are Github fine-grained personal access tokens. These can be
generated at <https://github.com/settings/personal-access-tokens>.

TODO: which exact permissions are required in the fine grained tokens?

## Troubleshooting

The following assumes you are logged in as root (resp. used `sudo` to become root)
on the webserver.

If updates stop working, a good first place to look at is this output of this:

    systemctl --user status oscar-website.service oscar-website.path oscar-website.timer

This prints a log with extra info. However, it might also say "service not
found". In that case, make sure that `oscar-website.service`,
`oscar-website.path`, and `oscar-website.timer` are installed and enabled:

    cp ~/data/oscar-website/etc/oscar-website.* ~/.config/systemd/user
    systemctl --user enable oscar-website.service oscar-website.path oscar-website.timer

Also helpful is to study the log for the relevant systemd units

    journalctl --user -f -u "oscar-website.*"

A problem that sometimes happens (e.g. if one directly pokes into the git
clone) are broken file permissions which can impede further operations, such
as git pulling updates or jekyll updating the website. To fix these, run the
following as root:

    chown -R www-mathe-oscar:www-mathe-oscar ~/data/oscar-website
    chown -R www-mathe-oscar:www-mathe-oscar ~/data/http

    touch ~/data/oscar-website.trigger
    chown www-mathe-oscar:www-mathe-oscar ~/data/oscar-website.trigger
    chmod 0664 ~/data/oscar-website.trigger


## Initial setup / what if the server VM is upgraded

### Requirements

- Ubuntu or Debian VM
- Python 3 with pip (`apt install python3 python3-pip`)
- Apache 2 (`apt install apache2`)
- Ruby 3.2 or newer with development headers (CI uses Ruby 3.3) and the Bundler version
  listed under `BUNDLED WITH` in `Gemfile.lock`
- PHP (only for the webhook) (`apt install libapache2-mod-php ; a2enmod php7.4`)

CI and the server install the gems pinned in `Gemfile.lock`. Dependabot
checks for gem updates weekly. To change the Bundler version, run
`bundle update --bundler=VERSION` in a development checkout and commit the
updated lockfile. If the service needs that version installed, use
`gem install bundler -v VERSION` for the account running the deployment.

## Further steps as `root`

1. Set up a user `www-mathe-oscar` in group `www-mathe-oscar`

2. Set up an Apache2 site with data in `~/data/http/` (or modify the units
   here for alternate locations); ensure `www-mathe-oscar` owns it, i.e.

        chown -R www-mathe-oscar:www-mathe-oscar ~/data/http

   In the config for that site, make sure to set `GITHUB_WEBHOOK_SECRET` as described
   elsewhere in this file, and enable PHP.
   Of course also set up SSL/TLS and a scheme to update the certificates.

3. Activate systemd user units:

        loginctl enable-linger www-mathe-oscar

## Further steps as `www-mathe-oscar`

As `www-mathe-oscar:www-mathe-oscar`  (`sudo -u www-mathe-oscar -g www-mathe-oscar bash`):

In the `www-mathe-oscar` home directory add symlinks pointing to the web
server directories:

        ln -s /srv/www/www-mathe-oscar/data ~/data
        ln -s /srv/www/www-mathe-oscar/data/http ~/data/http

Then clone the `oscar-website` git repository inside the data directory, i.e.,
as `~/data/oscar-website` (otherwise adjust `oscar-website.service`). Also do

    touch ~/data/oscar-website.trigger
    chown www-mathe-oscar:www-mathe-oscar ~/data/oscar-website.trigger
    chmod 0644 ~/data/oscar-website.trigger

Next install and activate the systemd units:

    mkdir -p ~/.config/systemd/user/
    cp ~/data/oscar-website/etc/oscar-website.* ~/.config/systemd/user/
    systemctl --user enable oscar-website.service oscar-website.path oscar-website.timer
    systemctl --user start oscar-website.service oscar-website.path oscar-website.timer


## On GitHub

Go to <https://github.com/oscar-system/oscar-website/settings/hooks> and
make sure the webhook there is setup right:

 - Payload URL: <https://www.oscar-system.org/webhook.php>
 - Content-type: `application/x-www-form-urlencoded` (TODO: switch to JSON at some point?)
 - Secret should of course match `GITHUB_WEBHOOK_SECRET` used elsewhere
 - enable SSL validation
 - trigger: "just the push event"
