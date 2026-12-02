function m --description "Worktree workflow helper (worktrunk + herdr + claude/opencode) and misc utilities"
    switch $argv[1]
        case start switch
            # m start my-feature                              → new worktree + branch, cd, rename window, launch the AI harness
            # m start my-feature -- "prompt"                   → same, but starts the AI harness with an initial prompt
            # m start https://github.com/OWNER/REPO/issues/N   → worktree name derived from the issue title,
            #                                                     the AI harness launched with "Execute <url>" as its prompt
            #                                                     (unless a prompt is given explicitly via --)
            # m switch mattijs/case-hub-data-grid              → switch to an existing worktree/branch, cd, rename window, launch the AI harness
            # m switch mattijs/case-hub-data-grid -- "prompt"  → same, but starts the AI harness with an initial prompt
            set -l harness claude
            if set -q M_HARNESS; and test -n "$M_HARNESS"
                set harness $M_HARNESS
            end
            if test "$harness" != claude; and test "$harness" != opencode
                echo "m: unsupported M_HARNESS '$harness' (expected 'claude' or 'opencode')" >&2
                return 1
            end

            set -l wt_flags
            set -l rest
            if test "$argv[1]" = start
                set wt_flags --create
                set -l parts (string match -r '^https?://github\.com/([^/]+)/([^/]+)/issues/([0-9]+)' -- $argv[2])
                if test (count $parts) -eq 4
                    set -l owner $parts[2]
                    set -l repo $parts[3]
                    set -l num $parts[4]
                    set -l title (gh issue view $num --repo "$owner/$repo" --json title -q .title)
                    or return 1
                    set -l slug (echo $title | tr '[:upper:]' '[:lower:]' | tr -c '[:alnum:]' '-' | tr -s '-' | sed 's/^-*//;s/-*$//')
                    # Long titles make unwieldy worktree/branch names (herdr tab titles,
                    # prompts, etc) — no clean way to auto-truncate without cutting words
                    # mid-word, so ask instead of guessing.
                    if test (string length -- $slug) -gt 40
                        echo "Issue title makes a long worktree name: issue-$num-$slug"
                        read -l -P "Shorten it: " -c "$slug" custom
                        if test -n "$custom"
                            set slug (echo $custom | tr '[:upper:]' '[:lower:]' | tr -c '[:alnum:]' '-' | tr -s '-' | sed 's/^-*//;s/-*$//')
                        end
                    end
                    if test (count $argv) -gt 2
                        set rest "issue-$num-$slug" $argv[3..-1]
                    else
                        # Spell out the closing keyword explicitly — left implicit,
                        # Claude reliably opens the PR without it and the issue is
                        # left open after merge.
                        set rest "issue-$num-$slug" -- "Execute $argv[2]. When you open the PR, include \"Closes #$num\" in the description so merging it closes this issue."
                    end
                else
                    set rest $argv[2..-1]
                end
            else
                set rest $argv[2..-1]
            end

            if test "$harness" = opencode
                set -l separator_index (contains -i -- -- $rest)
                if test -n "$separator_index"
                    set -l prompt_index (math $separator_index + 1)
                    if test (count $rest) -ge $prompt_index; and not string match -q -- '-*' "$rest[$prompt_index]"
                        set rest $rest[1..$separator_index] --prompt $rest[$prompt_index..-1]
                    end
                end
            end

            wt switch $wt_flags -x $harness $rest
        case cleanup
            # Tear down the current worktree, then kill the herdr tab.
            # `wt remove` refuses a dirty worktree (and deletes the branch
            # only if it's already merged), so the tab is killed only
            # when teardown actually succeeded. --foreground makes it block
            # until the directory is actually gone — otherwise removal
            # continues in the background and gets killed along with the
            # tab before it finishes, leaving an empty leftover dir.
            # Extra flags pass through:
            #   m cleanup --force   remove even if dirty
            #   m cleanup --reap    also kill leftover dev servers
            wt remove --foreground $argv[2..-1]; or return 1
            if test -n "$HERDR_ENV"
                # herdr refuses to close a tab if it's the last one in its
                # workspace (would leave an empty workspace behind), so fall
                # back to closing the whole workspace in that case.
                herdr tab close "$HERDR_TAB_ID" 2>/dev/null; or herdr workspace close "$HERDR_WORKSPACE_ID"
            end
        case prune
            # Bulk-remove worktrees/branches already merged into the default
            # branch (stale ones left behind after a manual merge, forgotten
            # `m cleanup`, etc). Skips the main worktree, locked worktrees,
            # and anything younger than 1 day. Doesn't touch herdr tabs for
            # the removed worktrees — only `m cleanup` does that.
            #   m prune --dry-run   preview without removing anything
            wt step prune $argv[2..-1]
        case paste-image
            # Paste the clipboard image, scp it to hl-claude:/tmp, print the remote path.
            set -l tmp (mktemp /tmp/paste-image-XXXXXX)
            set -l local_path $tmp.png
            mv $tmp $local_path

            if not pngpaste $local_path
                rm -f $local_path
                echo "m paste-image: no image on clipboard" >&2
                return 1
            end

            set -l remote_path /tmp/(basename $local_path)
            if not scp -q $local_path hl-claude:$remote_path
                rm -f $local_path
                return 1
            end

            rm -f $local_path
            echo -n $remote_path | pbcopy
            echo $remote_path
        case '*'
            echo "usage: m start <name> [-- <prompt>]"
            echo "       m switch <branch> [-- <prompt>]"
            echo "       m cleanup [--force] [--reap]"
            echo "       m prune [--dry-run] [--min-age <duration>]"
            echo "       m paste-image"
            echo "       harness: defaults to claude; set M_HARNESS=opencode (e.g. set -U M_HARNESS opencode)"
            return 1
    end
end
