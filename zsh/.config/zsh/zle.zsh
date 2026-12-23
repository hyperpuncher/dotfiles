# Pure-zsh syntax highlighting, autosuggestions, and history substring search

zmodload zsh/parameter

typeset -ga _z_hist=() _z_recent=() _z_sub_matches=() _z_hl_base=()
typeset -gA _z_cmd_cache=()
typeset -g _z_hl_buf="" _z_miss="" _z_sub_query=""
typeset -gi _z_sub_idx=0 _z_sub_all=0

function _z_hist_init() {
	_z_hist=("${(@)history}")
	_z_recent=()
	_z_miss=""
}

function _z_is_valid_cmd() {
	local w=$1 p
	[[ -n ${_z_cmd_cache[$w]} ]] && return 0
	if [[ -n ${builtins[$w]} || -n ${aliases[$w]} || -n ${functions[$w]} || -n ${commands[$w]} ]] || ((${reswords[(Ie)$w]})); then
		_z_cmd_cache[$w]=1
		return 0
	fi
	p=${w/#\~/$HOME}
	[[ ($w == */* && (-x $p || -d $p)) || -d $p ]]
}

function _z_highlight_span() {
	local buf=$1
	local -i base=$2 depth=$3
	((depth > 4)) && return
	local -a tokens=("${(@Z+cn+)buf}")
	local tok rest=$buf style trimmed p w inner pre
	local -i pos=0 len=0 gap=0 cmd_pos=1 start=0

	for tok in "${tokens[@]}"; do
		trimmed=${rest##[[:space:]]##}
		gap=$((${#rest} - ${#trimmed}))
		((gap)) && [[ ${rest[1,gap]} == *$'\n'* ]] && cmd_pos=1
		((pos += gap))
		rest=$trimmed
		len=${#tok}
		if [[ ${rest[1,len]} != "$tok" ]]; then
			rest=${rest[len+1,-1]}
			((pos += len))
			continue
		fi
		rest=${rest[len+1,-1]}

		style=""
		case $tok in
		';' | '|' | '|&' | '&&' | '||' | '&' | '(' | '{')
			style="fg=3"
			cmd_pos=1
			;;
		')' | '}' | '<'* | '>'* | [0-9]'<'* | [0-9]'>'*)
			style="fg=3"
			;;
		'#'*)
			style="fg=244"
			;;
		*)
			if ((cmd_pos)); then
				if [[ $tok == [A-Za-z_][A-Za-z0-9_]#=* ]]; then
					style="fg=6"
				elif [[ $tok == (sudo|command|builtin|noglob|nocorrect|exec|env|time|runapp|then|do|else|elif|!) ]]; then
					style="fg=2"
				else
					w=${tok#\\}
					if _z_is_valid_cmd "$w"; then
						style="fg=2"
					else
						style="fg=1,bold"
					fi
					cmd_pos=0
				fi
			else
				case $tok in
				"'"* | '"'* | "$'"*) style="fg=3" ;;
				-*) style="fg=6" ;;
				*)
					p=${tok/#\~/$HOME}
					[[ -e $p ]] && style="fg=5,underline"
					;;
				esac
			fi
			;;
		esac

		[[ -n $style ]] && _z_hl_base+=("$((base + pos)) $((base + pos + len)) $style memo=zle")
		if [[ $tok != "'"* && $tok == *'$('*')'* ]]; then
			pre=${tok%%'$('*}
			inner=${tok#*'$('}
			inner=${inner%\)*}
			start=$((base + pos + ${#pre} + 2))
			[[ -n $inner ]] && _z_highlight_span "$inner" $start $((depth + 1))
		fi
		((pos += len))
	done
}

function _z_highlight() {
	setopt localoptions extended_glob
	local buf=$BUFFER
	[[ $buf == $_z_hl_buf ]] && return
	_z_hl_buf=$buf
	_z_hl_base=()
	[[ -z $buf ]] && return
	_z_highlight_span "$buf" 0 0
}

function _z_suggest() {
	local buf=$BUFFER
	if [[ -z $buf || $buf == *$'\n'* || ${#buf} -gt 80 || $REGION_ACTIVE -ne 0 ]]; then
		POSTDISPLAY=""
		return
	fi
	if [[ -n $_z_miss && $buf == "${_z_miss}"* ]]; then
		POSTDISPLAY=""
		return
	fi
	local pat="${(b)buf}?*"
	local match=${_z_recent[(r)$pat]}
	[[ -z $match ]] && match=${_z_hist[(r)$pat]}
	if [[ -n $match ]]; then
		_z_miss=""
		POSTDISPLAY="${match#$buf}"
	else
		_z_miss=$buf
		POSTDISPLAY=""
	fi
}

function _z_pre_redraw() {
	((PENDING || KEYS_QUEUED_COUNT)) && return
	_z_highlight
	_z_suggest
	region_highlight=("${(@)region_highlight:#*memo=zle}" "${_z_hl_base[@]}")
	if [[ -n $POSTDISPLAY ]]; then
		region_highlight+=("${#BUFFER} $((${#BUFFER} + ${#POSTDISPLAY})) fg=244 memo=zle")
	fi
}

function _z_line_finish() {
	POSTDISPLAY=""
	_z_sub_idx=0
	_z_sub_all=0
	_z_sub_query=""
	_z_sub_matches=()
	((${+functions[_p_zle_line_finish]})) && _p_zle_line_finish
}

function _z_accept_or_move() {
	if ((CURSOR == ${#BUFFER})) && [[ -n $POSTDISPLAY ]]; then
		BUFFER+=$POSTDISPLAY
		POSTDISPLAY=""
		CURSOR=${#BUFFER}
	elif [[ $WIDGET == _z_accept_or_eol ]]; then
		zle .end-of-line
	else
		zle .forward-char
	fi
}

function _z_accept_word_or_forward() {
	if ((CURSOR == ${#BUFFER})) && [[ -n $POSTDISPLAY ]]; then
		local rest=$POSTDISPLAY
		local lead=${rest%%[^[:space:]]*}
		local after=${rest#$lead}
		local word=${after%%[[:space:]]*}
		BUFFER+="${lead}${word}"
		POSTDISPLAY="${rest#${lead}${word}}"
		CURSOR=${#BUFFER}
	else
		zle .forward-word
	fi
}

function _z_hist_get() {
	local -i idx=$1
	if ((_z_sub_all)); then
		local -i rlen=${#_z_recent}
		if ((idx <= rlen)); then
			REPLY=${_z_recent[$idx]}
		else
			REPLY=${_z_hist[$((idx - rlen))]}
		fi
	else
		REPLY=${_z_sub_matches[$idx]}
	fi
}

function _z_hist_search_up() {
	setopt localoptions extended_glob
	if [[ $LASTWIDGET != _z_hist_search_* ]]; then
		_z_sub_query=$BUFFER
		_z_sub_idx=0
		if [[ -z $_z_sub_query ]]; then
			_z_sub_all=1
			_z_sub_matches=()
		else
			_z_sub_all=0
			local pat="*(#i)${(b)_z_sub_query}*"
			_z_sub_matches=("${(@M)_z_recent:#$~pat}" "${(@M)_z_hist:#$~pat}")
		fi
	fi
	local -i total=$((${_z_sub_all} ? ${#_z_recent} + ${#_z_hist} : ${#_z_sub_matches}))
	if ((_z_sub_idx < total)); then
		((_z_sub_idx++))
		_z_hist_get $_z_sub_idx
		BUFFER=$REPLY
		POSTDISPLAY=""
		CURSOR=${#BUFFER}
	fi
}

function _z_hist_search_down() {
	[[ $LASTWIDGET != _z_hist_search_* ]] && return
	if ((_z_sub_idx > 1)); then
		((_z_sub_idx--))
		_z_hist_get $_z_sub_idx
		BUFFER=$REPLY
		POSTDISPLAY=""
		CURSOR=${#BUFFER}
	elif ((_z_sub_idx == 1)); then
		_z_sub_idx=0
		BUFFER=$_z_sub_query
		CURSOR=${#BUFFER}
	fi
}

zle -N zle-line-pre-redraw _z_pre_redraw
zle -N zle-line-finish _z_line_finish
zle -N _z_accept_or_forward _z_accept_or_move
zle -N _z_accept_or_eol _z_accept_or_move
zle -N _z_accept_word_or_forward
zle -N _z_hist_search_up
function _z_ctrl_r() {
	local selected
	print -n -- $'\r\e[K' >$TTY
	selected=$(
		printf '%s\0' "${_z_recent[@]}" "${_z_hist[@]}" |
			perl -0 -ne '
				chomp;
				s/\s+\z//;
				next unless length && !$seen{$_}++;
				s/\e\[[0-9;]*m//g;
				s/^(\S+)/\e[32m$1\e[0m/;
				s/(\s)(-[A-Za-z0-9_-]+)/$1\e[36m$2\e[0m/g;
				s/(\x27[^\x27]*\x27|"[^"]*")/\e[33m$1\e[0m/g;
				s/(\s)(\|\||&&|\||>>?|<<?)(\s)/$1\e[33m$2\e[0m$3/g;
				print "$_\0";
			' |
			command fzf --ansi --read0 --scheme=history --tiebreak=index --query="$LBUFFER"
	)
	print -n -- $'\e['"${LINES:-24};1H" >$TTY
	if [[ -n $selected ]]; then
		BUFFER=$selected
		POSTDISPLAY=""
		CURSOR=${#BUFFER}
	fi
	zle reset-prompt
}

zle -N _z_hist_search_down
zle -N _z_ctrl_r

bindkey '^[[C' _z_accept_or_forward
bindkey '^[OC' _z_accept_or_forward
bindkey '^[[1;5C' _z_accept_word_or_forward
bindkey '^[[F' _z_accept_or_eol
bindkey '^[OF' _z_accept_or_eol
bindkey '^E' _z_accept_or_eol
bindkey '^[[A' _z_hist_search_up
bindkey '^[OA' _z_hist_search_up
bindkey '^[[B' _z_hist_search_down
bindkey '^[OB' _z_hist_search_down
bindkey '^R' _z_ctrl_r

_z_hist_init
