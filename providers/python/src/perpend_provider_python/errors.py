"""The errors of the provider."""


class ProviderError(Exception):
    """An error that stops the provider, with a message for the user."""


class FileError(Exception):
    """An error about one file: the provider could not scan it.  The message is
    the reason only, such as `the code is nested too deeply`, without the path
    of the file.  The reason goes into the record of that file, which already
    has the path.

    Such an error does not stop the provider.  A repository can hold a file that
    is broken on purpose, such as the data of a test, and one such file must not
    hide the imports of every other file.
    """
