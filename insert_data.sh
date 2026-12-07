#! /bin/bash

if [[ $1 == "test" ]]
then
  PSQL="psql --username=postgres --dbname=worldcuptest -t --no-align -c"
else
  PSQL="psql --username=freecodecamp --dbname=worldcup -t --no-align -c"
fi

# Do not change code above this line. Use the PSQL variable above to query your database.

# Make the script safe to re-run: empty both tables (and reset the serial counters).
$PSQL "TRUNCATE TABLE games, teams RESTART IDENTITY;" > /dev/null

# Build one SQL batch instead of querying once per row, so the script finishes
# well within the 20 second test limit. Team IDs are never hard-coded: each
# game picks them up from the teams table with a subquery on the team name.
SQL=""
GAME_COUNT=0
declare -A ADDED_TEAMS

while IFS="," read -r YEAR ROUND WINNER OPPONENT WINNER_GOALS OPPONENT_GOALS
do
  # Remove a possible UTF-8 BOM or Windows carriage return from the first field.
  YEAR=${YEAR#$'\xef\xbb\xbf'}
  YEAR=${YEAR%$'\r'}

  # Skip the CSV header (and any blank line at the end of the file).
  if [[ $YEAR == "year" || -z $YEAR ]]
  then
    continue
  fi

  # Strip a possible Windows carriage return from the last CSV field.
  OPPONENT_GOALS=${OPPONENT_GOALS%$'\r'}

  # Add each distinct team only once.
  for TEAM in "$WINNER" "$OPPONENT"
  do
    if [[ -z ${ADDED_TEAMS[$TEAM]} ]]
    then
      ADDED_TEAMS[$TEAM]=1
      SQL+="INSERT INTO teams(name) VALUES('$TEAM');"
    fi
  done

  SQL+="INSERT INTO games(year, round, winner_id, opponent_id, winner_goals, opponent_goals) VALUES($YEAR, '$ROUND', (SELECT team_id FROM teams WHERE name='$WINNER'), (SELECT team_id FROM teams WHERE name='$OPPONENT'), $WINNER_GOALS, $OPPONENT_GOALS);"
  ((GAME_COUNT++))
done < games.csv

$PSQL "$SQL" > /dev/null

echo "Inserted ${#ADDED_TEAMS[@]} teams and $GAME_COUNT games."
