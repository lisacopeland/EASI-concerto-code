
concerto.log("hi from finalize session and email notification")
  status <- 2
discontinued <- as.integer(
  tolower(as.character(testStatus$discontinued)) == "true"
)
if (testStatus$discontinued) {
  endReason <- paste0("Discontinued on item #", testStatus$itemDiscontinuedOn, " reason: ", testStatus$discontinueReason$label)
  
} else {
  endReason <- "All items submitted successfully"  
}


sessionTable = paste0(test$code, "_sessions")
discontinueReason <- testStatus$discontinueReason

if (is.null(discontinueReason)) {
  discontinueReason <- ""
} else if (is.list(discontinueReason)) {
  discontinueReason <- as.character(
    jsonlite::toJSON(discontinueReason, auto_unbox = TRUE)
  )
} else if (is.na(discontinueReason)) {
  discontinueReason <- ""
}
concerto.table.query(
  "
  UPDATE {{sessionTable}} SET
    status = '{{status}}',
    statusDescription = '{{reason}}',
    discontinued = '{{discontinued}}',
    discontinueReason = NULLIF('{{discontinueReason}}', ''),
    itemsCompleted = '{{itemsCompleted}}',
    timeFinished = NOW()
  WHERE id = '{{id}}'
  ",
  list(
    sessionTable = sessionTable,
    status = status,
    reason = endReason,
    discontinued = discontinued,
    discontinueReason = discontinueReason,
    itemsCompleted = testStatus$itemsCompleted,
    id = session$id
  )
)
concerto.test.run("EASI-email-test-completed", list(
  participant=participant,
  test=test
))
