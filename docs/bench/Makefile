# The five sources use only bounded i64 expressions and simple blocks.
SHELL := /bin/bash
.ONESHELL:
.SHELLFLAGS := -euo pipefail -c
export LC_ALL := C
src := $(dir $(abspath $(firstword $(MAKEFILE_LIST))))
.PHONY: bench
bench:
	mkdir trials
	cd trials
	printf '{\n'
	sep=''
	for k in dot hash sort scan route; do
	  f="$(src)$$k.aug"
	  "$(AUG)" build "$$f" --backend x64-elf --fn main --opt 3 -o aug >&2
	  "$(AUG)" build "$$f" --backend c11 --fn main --opt 3 -o c11 >&2
	  sed -E '/^(module|arena)/d; /^fn /d; $$d; s/^ +//; /^end$$/{s/.*/}/; b;}; /^else$$/{s/.*/} else {/; b;}; /^(while|if) /{s/^([a-z]+) (.*)/\1 (\2) {/; b;}; s/$$/;/' "$$f" >body
	  { echo '#include <stdio.h>'
	    echo 'typedef long long i64; static i64 kernel(void) {'
	    sed -E 's/let mut (.)[:].*alloc\(([0-9]+)\);/i64 \1[\2]={0};/;s/let (mut )?/i64 /' body
	    echo '} int main(void){printf("%lld\n", kernel());}'
	  } >ref.c
	  { echo 'fn kernel() -> i64 {'
	    sed -E 's/let mut (.)[:].*alloc\(([0-9]+)\);/let mut \1 = [0i64; \2];/; t; s/let (mut )?([a-z]+) =/let \1\2: i64 =/; s/\[([^]]+)\]/[(\1) as usize]/g' body
	    echo '} fn main(){println!("{}", kernel());}'
	  } >ref.rs
	  gcc -O3 -march=native ref.c -o ccbin
	  rustc -A unused_parens -C opt-level=3 -C target-cpu=native ref.rs -o rsbin
	  ./aug >gold
	  printf '%s "%s":{"output":"%s"' "$$sep" "$$k" "$$(cat gold)"
	  TIMEFORMAT='%6R'
	  for order in 'aug ccbin rsbin c11' 'rsbin c11 aug ccbin' 'ccbin rsbin c11 aug' 'c11 aug ccbin rsbin' 'aug ccbin rsbin c11' 'rsbin ccbin aug c11' 'c11 rsbin ccbin aug'; do
	    for b in $$order; do
	      { time ./"$$b" >check; } 2>>"$$b.times"
	      cmp gold check
	    done
	  done
	  for b in aug c11 ccbin rsbin; do
	    printf ',"%s_seconds":[%s],"%s_median_s":%s' "$$b" "$$(paste -sd, "$$b.times")" "$$b" "$$(sort -n "$$b.times" | sed -n 4p)"
	    rm "$$b.times"
	  done
	  printf '}'
	  sep=$$',\n'
	done
	printf '\n}\n'
