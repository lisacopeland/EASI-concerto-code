concerto.log("hi from EASI-test__scoring__code.R")
concerto.log("settings: ")
concerto.log(
  jsonlite::toJSON(settings, pretty = TRUE, auto_unbox = TRUE)
)
concerto.log("sessions: ")
concerto.log(
  jsonlite::toJSON(session, pretty = TRUE, auto_unbox = TRUE)
)
runPraxisCompositeScoring <- function(settings, participant_id) {
  scoringModuleName <- "EASI-scoring-composite"
  concerto.log("hi from run composite scoring, here we go!")
  scoringResult <- concerto.test.run(scoringModuleName, list(
    settings = settings,
    participant_id = participant_id
  ))
}

runReactivityCompositeScoring <- function(settings, participant_id, compositeGroup) {
  scoringModuleName <- "EASI-scoring-composite"
  concerto.log("hi from run composite scoring, here we go!")
  scoringResult <- concerto.test.run(scoringModuleName, list(
    settings = settings,
    participant_id = participant_id,
    compositeGroup = compositeGroup
  ))
}


getCompositeGroups <- function(compositeGroup) {

    if (is.null(compositeGroup) ||
        length(compositeGroup) == 0 ||
        is.na(compositeGroup) ||
        compositeGroup == "") {
        return(character(0))
    }

    trimws(strsplit(compositeGroup, ",")[[1]])
}

items$test <- test$code
responses$test <- test$code
settings$testIteration <- session$testIteration
scores <- concerto$globals$easi$lib$calcScores(responses, items, settings)

if (is.null(scores)) {
  concerto.log("No scores returned from scoring module")
  scores <- list()
} else {
  concerto$globals$easi$lib$updateScoreTable(test$code, session$id, settings$participantId, scores)
}
compositeGroups <- getCompositeGroups(test$compositeGroup)

if ("PRAXIS" %in% compositeGroups) {
    # PRAXIS
    concerto.log("hi from test scoring code - going to invoke composite scoring")
    runPraxisCompositeScoring(settings, session$participant_id)
}

if ("REACTIVITY" %in% compositeGroups) {
    concerto.log("hi from test scoring code - going to invoke reactivity scoring")
    
}
