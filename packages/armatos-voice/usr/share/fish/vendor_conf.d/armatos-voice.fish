# Armatos voice for interactive fish: the same legion as the bash one.
# The acta, the imperator@roma prompt, Latin reports when orders fail or
# finish, the Senate for sudo, and fish's colours in gilt and rubric.
# Set ARMATOS_VOX=0 to silence it, ARMATOS_LINGUA=en for English, and
# ARMATOS_PS1=0 to keep your own fish_prompt.

status is-interactive; or return
test "$ARMATOS_VOX" = 0; and return
set -q _ARMATOS_VOICE_LOADED; and return
set -g _ARMATOS_VOICE_LOADED 1

# The words live in one place, the bash library; fish borrows them.
function vox --description 'The legion speaks: vox KEY [ARG...]'
    bash -c '. /usr/lib/armatos/voice.sh; vox "$@"' vox $argv
end

function vox_say
    isatty stdout; or return 0
    test "$ARMATOS_VOX" = 0; and return 0
    vox $argv
end

# --- The acta, once per terminal ---------------------------------------------
function fish_greeting
    if not set -q ARMATOS_NO_ACTA; and command -q acta
        acta
    end
end

# --- Prompt: imperator@roma ⚔ ~/dir › ----------------------------------------
if test "$ARMATOS_PS1" != 0
    if test "$TERM" = linux
        set -g _armatos_blade '×'
    else
        set -g _armatos_blade '⚔'
    end
    function fish_prompt
        set -l dir (string replace -r -- "^$HOME" '~' $PWD)
        printf '%simperator%s@%s %s%s%s %s › ' \
            (set_color c9a227) (set_color normal) (prompt_hostname) \
            (set_color b03a2e) $_armatos_blade (set_color normal) $dir
    end
end

# --- sudo asks the Senate -----------------------------------------------------
set -gx SUDO_PROMPT (vox senate %p)

# --- Reports from the field ---------------------------------------------------
# A failed order is reported; one that ran 10s or more and succeeded earns
# "Factum est". Ctrl-C (130) and unknown commands (127) stay quiet here.
function _armatos_report --on-event fish_postexec
    set -l st $status
    test -z "$argv[1]"; and return
    switch $st
        case 0
            if test "$CMD_DURATION" -ge 10000
                set_color c9a227
                vox done_time (math --scale=0 "$CMD_DURATION / 1000")s
                set_color normal
            end
        case 127 130 148
        case '*'
            set_color b03a2e
            vox failed $st
            set_color normal
            command -q haruspex; and vox haruspex
    end
end

# --- Unknown commands ---------------------------------------------------------
function fish_command_not_found
    set_color b03a2e
    vox unknown $argv[1] >&2
    set_color normal
end

# --- Farewell -----------------------------------------------------------------
function _armatos_vale --on-event fish_exit
    vox_say vale
end

# --- fish's own colours, in the foot palette ---------------------------------
# Global, so `fish_config` or your own set -U still win where you've set them.
set -g fish_color_command c9a227
set -g fish_color_keyword d4a72c
set -g fish_color_param e8e1d8
set -g fish_color_option d9d0c3
set -g fish_color_quote a3b56b
set -g fish_color_redirection 86b8ad
set -g fish_color_end b9739a
set -g fish_color_operator 86a3c3
set -g fish_color_escape 86b8ad
set -g fish_color_error e0533f
set -g fish_color_comment 7a7068 --italics
set -g fish_color_autosuggestion 7a7068
set -g fish_color_valid_path --underline
set -g fish_color_selection --background=c9a24a 16110f
set -g fish_color_search_match --background=5e0e18
set -g fish_pager_color_prefix c9a227 --bold
set -g fish_pager_color_completion e8e1d8
set -g fish_pager_color_description 7a7068 --italics
set -g fish_pager_color_progress 16110f --background=c9a227
set -g fish_pager_color_selected_background --background=5e0e18
