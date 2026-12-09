These are my public dotfiles. Use with:


```
# setup users/basic security
# run as root ONLY the first time you connect
wget -qO- https://raw.githubusercontent.com/xarxaxdev/dotfiles/main/bootstrap.sh | bash

# setup dotfiles
wget -qO- https://raw.githubusercontent.com/xarxaxdev/dotfiles/main/setup.sh | bash

# Then logout, next login all is setup


# Or just run everything and TRUST
wget -qO- xarxax.xyz/magic.sh | bash

```

This is how my dotfiles deal with bash setup (sourcing from bash_profile both profile and bashrc):

![Startup files decision tree](repo_startup_bash.svg)

This is the default flow for these files in any machine (no sourcing):

![Startup files decision tree](default_startup_bash.svg)
