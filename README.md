# habit: Break bad habits in the terminal

This is a script to help you break bad habits when using the terminal. Upon
running a command with `habit`, you will be prompted to see if you have
addressed all possible concerns/prerequisites before the command is executed.

## Installing

```shell
sudo make install
```

## Usage

Habit is mainly designed to be used in Bash aliases. After installing, put
something like the following in `~/.config/habits.csv`:

```csv
COMMAND,MESSAGE
git,Make sure you are on the right branch
git,Make sure your commit message is descriptive
git,Make sure your code works
rm,Make sure you really want to remove these files!
```

Each line is a command name, a comma and a message. The name must match the
command exactly as you type it, and a command can have several lines. Any
further comma starts a new reminder. There is no quoting, so a message cannot
contain a comma. The header line is optional. If you set `XDG_CONFIG_HOME`,
Habit looks for `habits.csv` there instead of in `~/.config`.

Modify your `.bashrc`:

```bash
alias git="habit git"
alias rm="habit rm"
```

Habit will now prompt you every time you run the command:

```bash
$ git commit
habit:
 - Make sure you are on the right branch
 - Make sure your commit message is descriptive
 - Make sure your code works
Did you address these concerns? (y/n):
```

Answer `y` to run the command. Any other answer cancels it. Commands that are
not in the file run without a prompt.

Habit asks and reads your answer on the terminal, so you can still pipe data
into and out of the command. Without a terminal, a command that is in the file
will not run. Run `habit --help` for a summary of the usage and file format.

Do not alias shell builtins such as `cd`, `export` or `source`. Habit runs as a
separate process, so they would have no effect on your shell.

## License

Copyright (c) 2025 Ben O'Neill <ben@oneill.sh>. This work is released under the
terms of the MIT License. See [LICENSE](LICENSE) for the license terms.
