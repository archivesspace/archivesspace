#!/bin/bash

export RESTORE_AGENT_DATES_CWD="$PWD"
export ASPACE_LAUNCHER_BASE="$("`dirname $0`"/find-base.sh)"

cd "$ASPACE_LAUNCHER_BASE/scripts"

export GEM_HOME="../gems"
export GEM_PATH=

export JRUBY=
for dir in ../gems/gems/jruby-*; do
    JRUBY="$JRUBY:$dir/lib/*"
done


java $JAVA_OPTS -cp "../lib/*$JRUBY" org.jruby.Main ../launcher/restore_agent_dates/lib/restore_agent_dates.rb ${1+"$@"}
