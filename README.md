Config files for my \*nix systems.

This repository includes dotfiles for Bash, Readline, Vim, tmux, Git, and more. Old dotfiles unused at the moment are archived in `_legacy`.

Managed with the [GNU Stow](https://www.gnu.org/software/stow/) utility.

### Codex

Unlike other configurations in this repository, the Codex security policy must be installed as a root-owned copy rather than symlinked to a user-writable file.

From the repository root:

    sudo install -o root -g wheel -m 0644 \
        codex/etc/codex/requirements.toml \
        /etc/codex/requirements.toml

## Resources

- [Using GNU Stow to manage your dotfiles](http://brandon.invergo.net/news/2012-05-26-using-gnu-stow-to-manage-your-dotfiles.html)
- [Consistent terminal colors with 16-ANSI-color Vim themes](https://jeffkreeftmeijer.com/vim-16-color/)

## License

[MIT](https://opensource.org/licenses/MIT)

## Author

[mrzool](http://mrzool.cc) <info@mrzool.cc>
