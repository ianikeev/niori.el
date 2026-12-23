#!/usr/bin/rexx
/*
 * bump-version.rexx
 *
 * Update first-party niori.el version declarations.
 *
 * Usage:
 *   ./bump-version.rexx NEW-VERSION
 *   ./bump-version.rexx NEW-VERSION --apply
 *
 * Updates:
 *   - ;; Version: declarations in first-party .el files
 *   - The version statement in niori.texi
 *
 * Excludes:
 *   - vendor/
 *   - tests/
 *
 * All changed files are validated and staged before replacement.
 * Original files are backed up before the commit phase.
 * If replacement fails, already replaced files are restored.
 */

parse arg newVersion mode
newVersion = strip(newVersion)
mode = translate(strip(mode))

manualFile = "niori.texi"
listFile = ".bump-version-files.tmp"

if newVersion = "" then do
    say "Usage: ./bump-version.rexx NEW-VERSION [--apply]"
    exit 1
end

if mode <> "" & mode <> "--APPLY" then do
    say "Error: the only supported option is --apply."
    exit 1
end

if \validVersion(newVersion) then do
    say "Error: expected a version such as 0.1.7."
    exit 1
end

applying = (mode = "--APPLY")

/* Refuse to overwrite an existing manifest. */
if stream(listFile, "C", "QUERY EXISTS") <> "" then do
    say "Error: temporary manifest already exists:" listFile
    exit 1
end

/* Discover first-party package source files. */
command = "find .",
          " -type d \( -name vendor -o -name tests \) -prune -o",
          " -type f -name '*.el' -print > " listFile

address SYSTEM command

if rc <> 0 then do
    say "Error: could not discover package source files."
    address SYSTEM "rm -f -- " listFile
    exit 1
end

/* Read manifest into an indexed stem. */
files.0 = 0

call stream listFile, "C", "OPEN READ"

do while lines(listFile) > 0
    file = strip(linein(listFile))

    if file <> "" then do
        files.0 = files.0 + 1
        index = files.0
        files.index = file
    end
end

call stream listFile, "C", "CLOSE"
address SYSTEM "rm -f -- " listFile

/* Add the Texinfo manual. */
files.0 = files.0 + 1
index = files.0
files.index = manualFile

say
say "Target version:" newVersion
say "Files discovered:" files.0
say

/* ------------------------------------------------------------ */
/* Pass 1: validate every target and report planned changes.    */
/* ------------------------------------------------------------ */

errors = 0
changes = 0

do i = 1 to files.0
    file = files.i

    if stream(file, "C", "QUERY EXISTS") = "" then do
        say "ERROR: File not found:" file
        errors = errors + 1
        iterate
    end

    count = 0
    oldVersion = ""

    call stream file, "C", "OPEN READ"

    do while lines(file) > 0
        line = linein(file)
        candidate = ""
        stripped = strip(line)

        if file = manualFile then do
            if right(stripped, 12) = "of niori.el." then do
                candidate = word(stripped, 1)

                if validVersion(candidate) then do
                    count = count + 1
                    oldVersion = candidate
                end
            end
        end
        else do
            if left(stripped, 11) = ";; Version:" then do
                candidate = strip(substr(stripped, 12))

                if validVersion(candidate) then do
                    count = count + 1
                    oldVersion = candidate
                end
            end
        end
    end

    call stream file, "C", "CLOSE"

    if count <> 1 then do
        say "ERROR:" file
        say "  Expected exactly one valid version declaration."
        say "  Found:" count
        errors = errors + 1
        iterate
    end

    if oldVersion = newVersion then do
        needsUpdate.i = 0
        say file "- already" newVersion
    end
    else do
        needsUpdate.i = 1
        say file
        say "  " oldVersion "->" newVersion
        changes = changes + 1
    end
end

say

if errors > 0 then do
    say "Aborted:" errors "validation error(s)."
    say "No files were changed."
    exit 1
end

if changes = 0 then do
    say "All declarations already use" newVersion
    exit 0
end

if \applying then do
    say "Preview only. No files were changed."
    say "Use --apply to perform the update."
    exit 0
end

/* ------------------------------------------------------------ */
/* Pass 2: stage all changed files.                              */
/* ------------------------------------------------------------ */

staged.0 = 0
errors = 0

do i = 1 to files.0
    if needsUpdate.i = 0 then
        iterate

    file = files.i
    temp = file || ".bump-tmp"

    if stream(temp, "C", "QUERY EXISTS") <> "" then do
        say "ERROR: Temporary file already exists:" temp
        errors = errors + 1
        iterate
    end

    count = 0

    call stream file, "C", "OPEN READ"
    call stream temp, "C", "OPEN WRITE"

    do while lines(file) > 0
        line = linein(file)
        updated = line
        stripped = strip(line)

        if file = manualFile then do
            if right(stripped, 12) = "of niori.el." then do
                candidate = word(stripped, 1)

                if validVersion(candidate) & candidate <> newVersion then do
                    leading = left(line, length(line) - length(stripped))
                    updated = leading || newVersion || " of niori.el."
                    count = count + 1
                end
            end
        end
        else do
            if left(stripped, 11) = ";; Version:" then do
                candidate = strip(substr(stripped, 12))

                if validVersion(candidate) & candidate <> newVersion then do
                    leading = left(line, length(line) - length(stripped))
                    updated = leading || ";; Version: " || newVersion
                    count = count + 1
                end
            end
        end

        call lineout temp, updated
    end

    call stream file, "C", "CLOSE"
    call stream temp, "C", "CLOSE"

    /* Every changed file must contain exactly one replacement. */
    if count <> 1 then do
        say "ERROR: Staging mismatch in" file
        say "  Expected: 1"
        say "  Actual:  " count
        address SYSTEM "rm -f -- " temp
        errors = errors + 1
        iterate
    end

    command = 'chmod --reference="' || file || '" "' || temp || '"'
    address SYSTEM command

    if rc <> 0 then do
        say "ERROR: Could not preserve permissions for" file
        address SYSTEM "rm -f -- " temp
        errors = errors + 1
        iterate
    end

    staged.0 = staged.0 + 1
    index = staged.0
    staged.index = file
end

if errors > 0 then do
    say
    say "Staging failed. Removing staged files."

    do i = 1 to staged.0
        file = staged.i
        address SYSTEM "rm -f -- " file || ".bump-tmp"
    end

    exit 1
end

/* ------------------------------------------------------------ */
/* Pass 3: back up all originals before replacing any of them.  */
/* ------------------------------------------------------------ */

say
say "Staged files:" staged.0
say "Creating backups..."

backups.0 = 0
errors = 0

do i = 1 to staged.0
    file = staged.i
    backup = file || ".bump-backup"

    if stream(backup, "C", "QUERY EXISTS") <> "" then do
        say "ERROR: Backup file already exists:" backup
        errors = errors + 1
        iterate
    end

    command = 'cp -p -- "' || file || '" "' || backup || '"'
    address SYSTEM command

    if rc <> 0 then do
        say "ERROR: Could not back up" file
        errors = errors + 1
        iterate
    end

    backups.0 = backups.0 + 1
    index = backups.0
    backups.index = file
end

if errors > 0 then do
    say
    say "Backup failed. Cleaning up staged files and backups."

    do i = 1 to staged.0
        file = staged.i
        address SYSTEM "rm -f -- " file || ".bump-tmp"
    end

    do i = 1 to backups.0
        file = backups.i
        address SYSTEM "rm -f -- " file || ".bump-backup"
    end

    exit 1
end

/* ------------------------------------------------------------ */
/* Pass 4: replace originals. Roll back if a replacement fails. */
/* ------------------------------------------------------------ */

say
say "Replacing originals..."

replaced.0 = 0
commitFailed = 0

do i = 1 to staged.0
    file = staged.i
    temp = file || ".bump-tmp"

    address SYSTEM "mv -- " temp " " file

    if rc <> 0 then do
        say "ERROR: Could not replace" file
        commitFailed = 1
        leave
    end

    replaced.0 = replaced.0 + 1
    index = replaced.0
    replaced.index = file
end

if commitFailed then do
    say
    say "Replacement failed. Rolling back..."

    rollbackErrors = 0

    do i = 1 to replaced.0
        file = replaced.i
        backup = file || ".bump-backup"

        command = 'cp -p -- "' || backup || '" "' || file || '"'
        address SYSTEM command

        if rc <> 0 then do
            say "ERROR: Could not restore" file
            rollbackErrors = rollbackErrors + 1
        end
        else
            say "Restored:" file
    end

    say

    if rollbackErrors = 0 then
        say "Rollback completed successfully."
    else do
        say "WARNING:" rollbackErrors "file(s) could not be restored."
        say "Backup files have been retained for manual recovery."
        exit 2
    end

    /* Clean up only after successful rollback. */
    do i = 1 to staged.0
        file = staged.i
        address SYSTEM "rm -f -- " file || ".bump-tmp"
    end

    do i = 1 to backups.0
        file = backups.i
        address SYSTEM "rm -f -- " file || ".bump-backup"
    end

    exit 1
end

/* ------------------------------------------------------------ */
/* Pass 5: successful commit. Remove temporary backups.         */
/* ------------------------------------------------------------ */

say
say "All replacements completed successfully."

do i = 1 to backups.0
    file = backups.i
    address SYSTEM "rm -f -- " file || ".bump-backup"
end

say "Updated" staged.0 "files to version" newVersion
exit 0


/* ------------------------------------------------------------ */
/* Validate a three-component numeric version.                  */
/* ------------------------------------------------------------ */

validVersion:
    procedure

    parse arg value
    parse var value vmajor "." vminor "." vpatch

    if vmajor = "" | vminor = "" | vpatch = "" then
        return 0

    if verify(vmajor, "0123456789") <> 0 then
        return 0

    if verify(vminor, "0123456789") <> 0 then
        return 0

    if verify(vpatch, "0123456789") <> 0 then
        return 0

    return 1
