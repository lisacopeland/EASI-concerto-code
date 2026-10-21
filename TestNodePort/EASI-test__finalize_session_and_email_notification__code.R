
concerto.log("hi from finalize session and email notification")

concerto.log(
  jsonlite::toJSON(session, pretty = TRUE, auto_unbox = TRUE)
)
concerto.log(
  jsonlite::toJSON(testStatus, pretty = TRUE, auto_unbox = TRUE)
)

  status <- 2
discontinued <- as.integer(
  tolower(as.character(testStatus$discontinued)) == "true"
)
if (testStatus$discontinued) {
  endReason <- paste0("Discontinued on item #", testStatus$itemDiscontinuedOn, " reason: ", testStatus$discontinueReason)
  
} else {
  endReason <- "All items submitted successfully"  
}


sessionTable = paste0(test$code, "_sessions")
concerto.table.query("UPDATE {{sessionTable}} SET status='{{status}}', statusDescription='{{reason}}', discontinued='{{discontinued}}', discontinueReason='{{discontinueReason}}', timeFinished=NOW() WHERE id='{{id}}'", 
list(sessionTable=sessionTable, status=status, reason=endReason, discontinued=discontinued, discontinueReason=testStatus$discontinueReason, id=session$id))

concerto.test.run("EASI-email-test-completed", list(
  participant=participant,
  test=test
))
