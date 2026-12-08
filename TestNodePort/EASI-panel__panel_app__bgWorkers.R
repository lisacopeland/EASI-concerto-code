getEnvOrFail <- function(name) {
  value <- Sys.getenv(name)
  if (is.null(value) || value == "") {
    stop(paste("Missing required environment variable:", name))
  }
  value
}

UserPoolId <- getEnvOrFail("USER_POOL_ID")
# SecretAccessKey = getEnvOrFail("AWS_SECRET_ACCESS_KEY")
# AccessKeyId = getEnvOrFail("AWS_ACCESS_KEY_ID")
# Region = getEnvOrFail("AWS_REGION")
cognitoClientId <- getEnvOrFail("COGNITO_CLIENT_ID")

getAdmin <- function(login, password) {
  # curl cognito to validate authn
  cognito <- ""
  id <- ""
  email <- ""
  type <- ""
  name <- ""
  gender <- ""
  library(httr)
  library(openssl)
  library(caTools)
  if (T) {
    cognito <- tryCatch(
      {
        loginObject <- list()
        rawJson <- ""
        if (login == "Code") {
          loginObject <- cognitoLogInCode(password)
        } else {
          loginObject <- cognitoLogInUserPassword(login, password)
        }
        response <- loginObject$response
        if (status_code(response) == 200) {
          rawJson <- toString(content(response, as = "text"))
          parsedJson <- fromJSON(rawJson)
          if ("ChallengeName" %in% names(parsedJson)) {
            if (
              getElement(parsedJson, "ChallengeName") == "NEW_PASSWORD_REQUIRED"
            ) {
              return(list(
                id = -3,
                parsedJson = parsedJson,
                error = "New Password is required."
              ))
            }
          }
          decodedJson <- parsedJson$AuthenticationResult
          # Splitting jwt at .'s so i can parse
          decodedJson$IdTokenRaw <- loginObject$IdToken
          decodedJson$AccessTokenRaw <- loginObject$AccessToken
          decodedJson$IdToken <- decodeJwt(loginObject$IdToken)
          decodedJson$AccessToken <- decodeJwt(loginObject$AccessToken)

          # TODO: Like, maybe store renewal token somewhere?
          email <- decodedJson$IdToken[[2]]$email
          name <- decodedJson$IdToken[[2]]$name
          gender <- decodedJson$IdToken[[2]]$gender
          type <- getElement(decodedJson$IdToken[[2]], "custom:type")
          researchGroup <- getElement(
            decodedJson$IdToken[[2]],
            "custom:researchGroup"
          )
          cohort <- getElement(decodedJson$IdToken[[2]], "custom:cohort")
          expirationDate <- getElement(
            decodedJson$IdToken[[2]],
            "custom:expirationDate"
          )
          usergroup <- getElement(decodedJson$IdToken[[2]], "custom:usergroup")
          country <- getElement(decodedJson$IdToken[[2]], "custom:country")
          profession <- getElement(decodedJson$IdToken[[2]], "custom:profession")
          highest_degree <- getElement(
            decodedJson$IdToken[[2]],
            "custom:highest_degree"
          ) # TODO: Normalize to camel case
          if (is.null(type)) {
            if (is.null(researchGroup)) {
              type <- 0
            } else {
              type <- 2
            }
          }

          if (is.null(expirationDate)) {
            # TODO: i COULD do logic with cohort, but why?
            expirationDate <- "1970-01-01 00:00:00"
          }

          admins <- concerto.table.query(
            "SELECT * FROM EASI_admins WHERE login='{{login}}' AND enabled=1",
            list(login = email)
          )
          if (nrow(admins) > 0) {
            # User already in table, update user record
            for (i in 1:nrow(admins)) {
              admin <- admins[i, ]
              id <- admin$id # Sets admin id for return
              params <- list(
                id = id,
                type = type,
                enabled = 1,
                researchGroup = researchGroup,
                email = email,
                name = name,
                gender = gender,
                cohort = cohort,
                expirationDate = expirationDate, # TODO: Normalize to camel case
                usergroup = usergroup,
                country = country,
                profession = profession,
                highestDegree = highest_degree # TODO: Normalize to camel case
              )
              concerto.table.query(
                "UPDATE EASI_admins SET type='{{type}}', enabled='{{enabled}}', researchGroup='{{researchGroup}}', email='{{email}}', cohort='{{cohort}}', expirationDate='{{expirationDate}}', profession='{{profession}}', country='{{country}}', usergroup='{{usergroup}}', gender='{{gender}}', name='{{name}}' WHERE id='{{id}}'",
                params
              )
            }
          } else {
            # User not in table
            # Trust cognito that this user belongs there, and insert it
            params <- list(
              id = id,
              type = type,
              enabled = 1,
              researchGroup = researchGroup,
              login = email,
              email = email,
              name = name,
              gender = gender,
              cohort = cohort,
              expirationDate = expirationDate, # TODO: Normalize to camel case
              usergroup = usergroup,
              country = country,
              profession = profession,
              highestDegree = highest_degree # TODO: Normalize to camel case
            )
            newUsers <- concerto.table.query(
              "INSERT INTO EASI_admins SET login='{{login}}', type='{{type}}', enabled='{{enabled}}', researchGroup='{{researchGroup}}', email='{{email}}', cohort='{{cohort}}', expirationDate='{{expirationDate}}', profession='{{profession}}', country='{{country}}', usergroup='{{usergroup}}', gender='{{gender}}', name='{{name}}'",
              params
            )
          }
          admins <- concerto.table.query(
            "SELECT * FROM EASI_admins WHERE login='{{login}}' AND enabled=1",
            list(login = email)
          )
          if (nrow(admins) > 0) {
            for (i in 1:nrow(admins)) {
              admin <- admins[i, ]
              id <- admin$id # Sets admin id for return

              return(list(
                id = id,
                login = admin$login,
                email = admin$email,
                type = admin$type,
                name = admin$name,
                gender = admin$gender,
                researchGroup = admin$researchGroup,
                cohort = admin$cohort,
                expirationDate = admin$expirationDate,
                profession = admin$profession,
                usergroup = admin$usergroup,
                country = admin$country,
                highestDegree = admin$highestDegree,
                cognito = decodedJson,
                refreshToken = decodedJson$RefreshToken,
                languageCode = admin$languageCode
              ))
            }
          }
        } else {
          paste(
            "Status code is: ",
            status_code(response),
            "\n Response is: ",
            content(response)
          )
          return(list(
            id = -1,
            status_code = status_code(response),
            content = content(response)
          ))
        }
      },
      warning = function(warn) {
        return(list(
          id = -2,
          rawJson = rawJson,
          error_message = paste("MY WARNING: ", warn)
        ))
      },
      error = function(err) {
        return(list(
          id = -2,
          rawJson = rawJson,
          error_message = paste("MY ERROR: ", err)
        ))
      }
    )
    return(cognito)
  } else {
    admins <- concerto.table.query(
      "SELECT * FROM EASI_admins WHERE login='{{login}}' AND enabled=1",
      list(login = login)
    )
    if (nrow(admins) > 0) {
      for (i in 1:nrow(admins)) {
        admin <- admins[i, ]
        if (!is.na(admin$algo)) {
          library(digest)
          password <- digest(password, admin$algo, serialize = F)
        }

        if (password == admin$password) {
          return(list(
            id = admin$id,
            login = admin$login,
            type = admin$type,
            researchGroup = admin$researchGroup,
            email = admin$email,
            name = admin$name,
            gender = admin$gender,
            cohort = admin$cohort,
            expirationDate = admin$expirationDate,
            profession = admin$profession,
            usergroup = admin$usergroup,
            country = admin$country,
            highestDegree = admin$highestDegree,
            languageCode = admin$languageCode
          ))
        }
      }
    }
  }
  return(NA)
}

refreshUserProfile <- function(user, token) {
  loginObject <- cognitoLogInRefreshToken(token)
  refreshToken <- loginObject$RefreshToken
  response <- loginObject$response
  admin <- list()
  if (status_code(response) == 200) {
    rawJson <- toString(content(response, as = "text"))
    parsedJson <- fromJSON(rawJson)

    decodedJson <- parsedJson$AuthenticationResult
    # Splitting jwt at .'s so i can parse
    decodedJson$IdTokenRaw <- loginObject$IdToken
    decodedJson$AccessTokenRaw <- loginObject$AccessToken
    decodedJson$IdToken <- decodeJwt(loginObject$IdToken)
    decodedJson$AccessToken <- decodeJwt(loginObject$AccessToken)

    email <- decodedJson$IdToken[[2]]$email
    name <- decodedJson$IdToken[[2]]$name
    gender <- decodedJson$IdToken[[2]]$gender
    type <- getElement(decodedJson$IdToken[[2]], "custom:type")
    researchGroup <- getElement(decodedJson$IdToken[[2]], "custom:researchGroup")
    cohort <- getElement(decodedJson$IdToken[[2]], "custom:cohort")
    expirationDate <- getElement(
      decodedJson$IdToken[[2]],
      "custom:expirationDate"
    )
    usergroup <- getElement(decodedJson$IdToken[[2]], "custom:usergroup")
    country <- getElement(decodedJson$IdToken[[2]], "custom:country")
    profession <- getElement(decodedJson$IdToken[[2]], "custom:profession")
    highest_degree <- getElement(
      decodedJson$IdToken[[2]],
      "custom:highest_degree"
    ) # TODO: Normalize to camel case
    if (is.null(type)) {
      if (is.null(researchGroup)) {
        type <- 0
      } else {
        type <- 2
      }
    }
    admins <- concerto.table.query(
      "SELECT * FROM EASI_admins WHERE login='{{login}}' AND enabled=1",
      list(login = email)
    )
    if (nrow(admins) > 0) {
      # Update user record
      for (i in 1:nrow(admins)) {
        admin <- admins[i, ]
        id <- admin$id # Sets admin id for return
        params <- list(
          id = id,
          type = type,
          enabled = 1,
          researchGroup = researchGroup,
          email = email,
          name = name,
          gender = gender,
          cohort = cohort,
          expirationDate = expirationDate, # TODO: Normalize to camel case
          usergroup = usergroup,
          country = country,
          profession = profession,
          highestDegree = highest_degree # TODO: Normalize to camel case
        )
        concerto.table.query(
          "UPDATE EASI_admins SET type='{{type}}', enabled='{{enabled}}', researchGroup='{{researchGroup}}', email='{{email}}', cohort='{{cohort}}', expirationDate='{{expirationDate}}', profession='{{profession}}', country='{{country}}', usergroup='{{usergroup}}', gender='{{gender}}', name='{{name}}' WHERE id='{{id}}'",
          params
        )
        # Fetch updated user record
        admins <- concerto.table.query(
          "SELECT * FROM EASI_admins WHERE id='{{id}}'",
          list(id = id)
        )
        if (nrow(admins) > 0) {
          for (i in 1:nrow(admins)) {
            admin <- admins[i, ]
            id <- admin$id # Sets admin id for return

            user <- list(
              id = id,
              login = admin$login,
              email = admin$email,
              type = admin$type,
              name = admin$name,
              gender = admin$gender,
              researchGroup = admin$researchGroup,
              cohort = admin$cohort,
              expirationDate = admin$expirationDate,
              profession = admin$profession,
              usergroup = admin$usergroup,
              country = admin$country,
              highestDegree = admin$highestDegree,
              cognito = decodedJson,
              languageCode = admin$languageCode,
              refreshToken = token
            )

            return(list(
              user = user,
              token = token,
              error = NULL
            ))
          }
        }
      }
    }
  } else {
    # refresh token not valid, logging out user
    returnValue <- list(
      user = NULL,
      token = NULL,
      error = NULL
    )
  }
}

updateUserProfile <- function(user, token) {
  library(httr)
  library(openssl)
  library(caTools)
  returnValue <- list()
  id <- user$id
  email <- user$email
  name <- user$name
  gender <- user$gender
  cohort <- user$cohort
  highestDegree <- user$highestDegree
  profession <- user$profession
  country <- user$country
  usergroup <- user$usergroup
  type <- user$type
  expirationDate <- user$expirationDate
  researchGroup <- user$researchGroup

  loginObject <- cognitoLogInRefreshToken(token)
  response <- loginObject$response
  if (status_code(response) == 200) {
    rawJson <- toString(content(response, as = "text"))
    parsedJson <- fromJSON(rawJson)

    decodedJson <- parsedJson$AuthenticationResult
    # Splitting jwt at .'s so i can parse
    decodedJson$IdTokenRaw <- loginObject$IdToken
    decodedJson$AccessTokenRaw <- loginObject$AccessToken
    decodedJson$IdToken <- decodeJwt(loginObject$IdToken)
    decodedJson$AccessToken <- decodeJwt(loginObject$AccessToken)
    if (is.null(type)) {
      if (is.null(researchGroup)) {
        type <- 0
      } else {
        type <- 2
      }
    }
    UserAttributes <- list(
      list(Name = "name", Value = name),
      list(Name = "gender", Value = gender),
      list(Name = "custom:cohort", Value = cohort),
      list(Name = "custom:highest_degree", Value = highestDegree),
      list(Name = "custom:profession", Value = profession),
      list(Name = "custom:type", Value = type),
      list(Name = "custom:researchGroup", Value = researchGroup),
      list(Name = "custom:country", Value = country),
      list(Name = "custom:usergroup", Value = usergroup)
    )
    error <- list()
    for (Attribute in UserAttributes) {
      body <- toJSON(list(
        AccessToken = decodedJson$AccessTokenRaw,
        UserAttributes = list(Attribute)
      ))
      response <- POST(
        "https://cognito-idp.eu-west-1.amazonaws.com",
        add_headers(
          "Content-Type" = "application/x-amz-json-1.1",
          "X-Amz-Target" = "AWSCognitoIdentityProviderService.UpdateUserAttributes"
        ),
        body = body,
        encode = "json"
      )
      if (status_code(response) != 200) {
        error[[Attribute$Name]] <- list(
          Attribute = Attribute,
          body = body,
          status_code = status_code(response)
        )
      }
    }

    params <- list(
      id = id,
      name = name,
      gender = gender,
      cohort = cohort,
      highestDegree = highestDegree,
      profession = profession,
      email = email,
      type = type,
      country = country,
      usergroup = usergroup,
      expirationDate = expirationDate,
      researchGroup = researchGroup
    )
    concerto.table.query(
      "UPDATE EASI_admins SET type='{{type}}', researchGroup='{{researchGroup}}', highestDegree='{{highestDegree}}', country='{{country}}', usergroup='{{usergroup}}', email='{{email}}', cohort='{{cohort}}', expirationDate='{{expirationDate}}', profession='{{profession}}', gender='{{gender}}', name='{{name}}' WHERE id='{{id}}'",
      params
    )
    admins <- concerto.table.query(
      "SELECT * FROM EASI_admins WHERE id='{{id}}' AND enabled=1",
      list(id = id)
    )
    if (nrow(admins) > 0) {
      for (i in 1:nrow(admins)) {
        admin <- admins[i, ]
        user <- list(
          id = id,
          login = admin$login,
          email = admin$email,
          type = admin$type,
          name = admin$name,
          gender = admin$gender,
          researchGroup = admin$researchGroup,
          cohort = admin$cohort,
          country = admin$country,
          usergroup = admin$usergroup,
          expirationDate = admin$expirationDate,
          profession = admin$profession,
          highestDegree = admin$highestDegree,
          refreshToken = token
        )
      }
    }
    returnValue <- list(
      user = user,
      token = token,
      error = NULL
    )
    if (length(error) > 0) {
      # https://www.statology.org/r-argument-is-of-length-zero/#:~:text=How%20to%20Avoid%20the%20Error
      # TODO: Figureout what happens if it errors
      returnValue <- list(
        user = user,
        token = token,
        error = error
      )
    }
  } else {
    # refresh token not valid, logging out user
    returnValue <- list(
      user = NULL,
      token = NULL,
      error = NULL
    )
  }
  returnValue
}

cognitoLogInUserPassword <- function(user, password) {
  #  library(httr)
  library(openssl)
  library(caTools)

  returnValue <- list()
  body <- toJSON(list(
    AuthParameters = list(
      USERNAME = user,
      PASSWORD = password
    ),
    AuthFlow = "USER_PASSWORD_AUTH",
    ClientId = cognitoClientId
  ))
  response <- POST(
    "https://cognito-idp.eu-west-1.amazonaws.com",
    add_headers(
      "Content-Type" = "application/x-amz-json-1.1",
      "X-Amz-Target" = "AWSCognitoIdentityProviderService.InitiateAuth"
    ),
    body = body,
    encode = "json"
  )

  if (status_code(response) == 200) {
    rawJson <- toString(content(response, as = "text"))
    parsedJson <- fromJSON(rawJson)
    if ("ChallengeName" %in% names(parsedJson)) {
      if (getElement(parsedJson, "ChallengeName") == "NEW_PASSWORD_REQUIRED") {
        returnValue <- list(
          id = -3,
          parsedJson = parsedJson,
          error = "New Password is required."
        )
      }
    } else {
      decodedJson <- parsedJson$AuthenticationResult
      returnValue <- list(
        response = response,
        body = body,
        IdTokenRaw = decodedJson$IdToken,
        AccessTokenRaw = decodedJson$AccessToken,
        RefreshTokenRaw = decodedJson$RefreshToken
      )
    }
  } else {
    list(
      response = response,
      body = body,
      IdTokenRaw = NULL,
      RefreshTokenRaw = NULL,
      AccessTokenRaw = NULL
    )
  }
}

cognitoLogInRefreshToken <- function(refreshToken) {
  library(httr)
  library(openssl)
  library(caTools)

  returnValue <- list()
  body <- toJSON(list(
    AuthParameters = list(
      REFRESH_TOKEN = refreshToken
    ),
    AuthFlow = "REFRESH_TOKEN_AUTH",
    ClientId = cognitoClientId
  ))
  response <- POST(
    "https://cognito-idp.eu-west-1.amazonaws.com",
    add_headers(
      "Content-Type" = "application/x-amz-json-1.1",
      "X-Amz-Target" = "AWSCognitoIdentityProviderService.InitiateAuth"
    ),
    body = body,
    encode = "json"
  )

  if (status_code(response) == 200) {
    rawJson <- toString(content(response, as = "text"))
    parsedJson <- fromJSON(rawJson)
    if ("ChallengeName" %in% names(parsedJson)) {
      if (getElement(parsedJson, "ChallengeName") == "NEW_PASSWORD_REQUIRED") {
        returnValue <- list(
          id = -3,
          parsedJson = parsedJson,
          error = "New Password is required."
        )
      }
    } else {
      decodedJson <- parsedJson$AuthenticationResult
      returnValue <- list(
        response = response,
        body = body,
        IdTokenRaw = decodedJson$IdToken,
        AccessTokenRaw = decodedJson$AccessToken
      )
    }
  } else {
    list(
      response = response,
      body = body,
      IdTokenRaw = NULL,
      AccessTokenRaw = NULL
    )
  }
}

cognitoLogInCode <- function(code) {
  library(httr)
  library(openssl)
  library(caTools)
  returnValue <- list()
  body <- paste0(
    "grant_type=authorization_code&code=",
    code,
    "&client_id=",
    cognitoClientId,
    "&redirect_uri=https%3A%2F%2Fwww.easitests.com%2Ftest%2Fpanel"
  )
  response <- POST(
    "https://login.easitests.com/oauth2/token",
    add_headers(
      "Content-Type" = "application/x-www-form-urlencoded",
      "Accept" = "application/json"
    ),
    body = body,
    encode = "json"
  )
  if (status_code(response) == 200) {
    rawJson <- toString(content(response, as = "text"))
    decodedJson <- fromJSON(rawJson)

    returnValue <- list(
      response = response,
      body = body,
      IdTokenRaw = decodedJson$id_token,
      AccessTokenRaw = decodedJson$access_token,
      RefreshTokenRaw = decodedJson$refresh_token
    )
  } else {
    returnValue <- list(
      response = response,
      body = body,
      IdTokenRaw = NULL,
      RefreshTokenRaw = NULL,
      AccessTokenRaw = NULL
    )
  }
  returnValue
}

decodeJwt <- function(rawJwt) {
  library(httr)
  library(openssl)
  library(caTools)
  splitRawJwt <- list(
    # Split jwt at periods
    strsplit(rawJwt, "\\.")[[1]][1],
    strsplit(rawJwt, "\\.")[[1]][2]
  )
  # padding base64 strings with = so i can parse
  # %% = 0 -> 0
  # %% = 1 -> 3
  # %% = 2 -> 2
  # %% = 3 -> 1
  modNum <- list(
    # number of equals to pad. Needs to be multiple of 4 characters, hence the modulus 4
    if ((nchar(splitRawJwt[[1]]) %% 4) == 0) {
      0
    } else {
      (4 - (nchar(splitRawJwt[[1]]) %% 4))
    },
    if ((nchar(splitRawJwt[[2]]) %% 4) == 0) {
      0
    } else {
      (4 - (nchar(splitRawJwt[[2]]) %% 4))
    }
  )
  splitRawPaddedJwt <- list(
    # padding equals using modNum
    paste0(
      splitRawJwt[[1]],
      strrep("=", modNum[[1]])
    ),
    paste0(
      splitRawJwt[[2]],
      strrep("=", modNum[[2]])
    )
  )
  parsedJwt <- list(
    fromJSON(base64decode(splitRawPaddedJwt[[1]], typeof("String"))),
    fromJSON(base64decode(splitRawPaddedJwt[[2]], typeof("String")))
  )
  parsedJwt
}

getOrderSql <- function(order, validColumns) {
  orderDir <- "ASC"

  if (substr(order, 1, 1) == "-") {
    orderDir <- "DESC"
    order <- substring(order, 2)
  }

  if (!order %in% names(validColumns)) {
    order <- names(validColumns)[1]
  }

  paste0(validColumns[[order]], " ", orderDir)
}

getFilterCompNumericSql <- function(filterName, filters, colName = filterName) {
  if (
    filters[[filterName]]$enabled && length(filters[[filterName]]$value) > 0
  ) {
    sql <- paste0("p.", colName, " IN ({{value}})")
    return(concerto.table.insertParams(
      sql,
      list(
        value = paste0(as.numeric(filters[[filterName]]$value), collapse = ",")
      )
    ))
  }
  NULL
}

getFilterCompTextArraySql <- function(
  filterName,
  filters,
  colName = filterName
) {
  if (
    filters[[filterName]]$enabled && length(filters[[filterName]]$value) > 0
  ) {
    sqlTemplate <- paste0("p.", colName, " = '{{value}}'")
    sql <- NULL
    for (i in 1:length(filters[[filterName]]$value)) {
      sql <- c(
        sql,
        concerto.table.insertParams(
          sqlTemplate,
          list(value = filters[[filterName]]$value[[i]])
        )
      )
    }
    return(paste0("(", paste0(sql, collapse = " OR "), ")"))
  }
  NULL
}

getFilterCompTextMultiArraySql <- function(
  filterName,
  filters,
  colName = filterName
) {
  if (
    filters[[filterName]]$enabled && length(filters[[filterName]]$value) > 0
  ) {
    sqlTemplate <- paste0("JSON_CONTAINS(p.", colName, ", '\"{{value}}\"')")
    sql <- NULL
    for (i in 1:length(filters[[filterName]]$value)) {
      sql <- c(
        sql,
        concerto.table.insertParams(
          sqlTemplate,
          list(value = filters[[filterName]]$value[[i]])
        )
      )
    }
    return(paste0("(", paste0(sql, collapse = " OR "), ")"))
  }
  NULL
}

getFilterCompTextSingleSql <- function(
  filterName,
  filters,
  colName = filterName,
  alias = "p"
) {
  prefix <- if (alias == "") "" else paste0(alias, ".")
  if (
    filters[[filterName]]$enabled &&
      length(filters[[filterName]]$value) > 0 &&
      filters[[filterName]]$value != ""
  ) {
    sql <- paste0(prefix, colName, " REGEXP '{{value}}'")
    return(concerto.table.insertParams(
      sql,
      list(value = filters[[filterName]]$value)
    ))
  }
  NULL
}

getFilterCompDateSql <- function(filterName, filters, colName = filterName) {
  if (filters[[filterName]]$enabled) {
    if (filters[[filterName]]$operator == "equal") {
      sql <- paste0("p.", colName, " = '{{value1}}'")
      return(concerto.table.insertParams(
        sql,
        list(value1 = filters[[filterName]]$value1)
      ))
    }
    if (filters[[filterName]]$operator == "lesser") {
      sql <- paste0("p.", colName, " < '{{value1}}'")
      return(concerto.table.insertParams(
        sql,
        list(value1 = filters[[filterName]]$value1)
      ))
    }
    if (filters[[filterName]]$operator == "lesserOrEqual") {
      sql <- paste0("p.", colName, " <= '{{value1}}'")
      return(concerto.table.insertParams(
        sql,
        list(value1 = filters[[filterName]]$value1)
      ))
    }
    if (filters[[filterName]]$operator == "greater") {
      sql <- paste0("p.", colName, " > '{{value1}}'")
      return(concerto.table.insertParams(
        sql,
        list(value1 = filters[[filterName]]$value1)
      ))
    }
    if (filters[[filterName]]$operator == "greaterOrEqual") {
      sql <- paste0("p.", colName, " >= '{{value1}}'")
      return(concerto.table.insertParams(
        sql,
        list(value1 = filters[[filterName]]$value1)
      ))
    }
    if (filters[[filterName]]$operator == "between") {
      sql <- paste0("(p.", colName, " BETWEEN '{{value1}}' AND '{{value2}}')")
      return(concerto.table.insertParams(
        sql,
        list(
          value1 = filters[[filterName]]$value1,
          value2 = filters[[filterName]]$value2
        )
      ))
    }
  }
  NULL
}

getFilterSql <- function(filters) {
  if (is.character(filters)) {
    filters <- jsonlite::fromJSON(filters, simplifyVector = FALSE)
  }

  comps <- 1

  # admin
  comps <- c(comps, getFilterCompTextSingleSql("admin", filters, "login", "a"))

  # archived
  comps <- c(comps, getFilterCompNumericSql("archived", filters))

  # assessmentReason
  comps <- c(comps, getFilterCompTextArraySql("assessmentReason", filters))

  # clinicalAssessmentReferrer
  comps <- c(
    comps,
    getFilterCompTextArraySql("clinicalAssessmentReferrer", filters)
  )

  # countryOfResidence
  comps <- c(comps, getFilterCompTextArraySql("countryOfResidence", filters))

  # customId
  comps <- c(comps, getFilterCompTextSingleSql("customId", filters))

  # dateOfBirth
  comps <- c(comps, getFilterCompDateSql("dateOfBirth", filters))

  # diagnoses
  comps <- c(comps, getFilterCompNumericSql("diagnoses", filters))

  # diagnosesSelected
  comps <- c(comps, getFilterCompTextMultiArraySql("diagnosesSelected", filters))

  # email
  comps <- c(comps, getFilterCompTextSingleSql("email", filters))

  # exportExclusion
  comps <- c(comps, getFilterCompNumericSql("exportExclusion", filters))

  # gender
  comps <- c(comps, getFilterCompTextArraySql("gender", filters))

  # id
  comps <- c(comps, getFilterCompTextSingleSql("id", filters))

  # initials
  comps <- c(comps, getFilterCompTextSingleSql("initials", filters))

  # lastAssessment
  comps <- c(
    comps,
    getFilterCompDateSql("lastAssessment", filters, "lastAssessmentDate")
  )

  # primaryLanguage
  comps <- c(
    comps,
    getFilterCompTextArraySql("primaryLanguage", filters, "languageCode")
  )

  # researchProjectSelected
  comps <- c(
    comps,
    getFilterCompTextMultiArraySql("researchProjectSelected", filters)
  )

  paste0(comps, collapse = " AND ")
}

getExcludedIdsSql <- function(excludedIds, alias = "") {
  if (length(excludedIds) == 0) {
    return("")
  }

  prefix <- if (alias == "") "" else paste0(alias, ".")

  excludedIds <- paste0(
    as.numeric(names(excludedIds)),
    collapse = ","
  )

  paste0(
    " AND ",
    prefix,
    "id NOT IN (",
    excludedIds,
    ")"
  )
}

getLimitSql <- function(query) {
  if (is.null(query$limit) || query$limit == "") {
    return("")
  }
  startIndex <- as.numeric(query$limit) * (as.numeric(query$page) - 1)
  paste0("LIMIT ", startIndex, ", ", query$limit)
}

getSearchStringSql <- function(searchString) {
  if (is.null(searchString) || trimws(searchString) == "") {
    return("")
  }

  searchString <- trimws(searchString)
  cols <- concerto.table.query("
    SELECT COLUMN_NAME
      FROM INFORMATION_SCHEMA.COLUMNS
      WHERE TABLE_SCHEMA = DATABASE()
      AND TABLE_NAME = 'EASI_participants'
      AND DATA_TYPE IN (
       'char',
       'varchar',
       'text',
       'mediumtext',
       'longtext'
      )
    ")

  if (is.null(cols) || nrow(cols) == 0) {
    return("")
  }

  escapedSearchString <- gsub("'", "''", searchString)
  searchConditions <- paste(
    paste0("p.", cols$COLUMN_NAME, " LIKE '%", escapedSearchString, "%'"),
    collapse = " OR "
  )

  return(paste0(" AND (", searchConditions, ")"))
}

fetchAdmins <- function(query) {
  admin <- c.get("admin", T)
  if (!is.list(admin)) {
    return(NULL)
  }
  if (admin$type != 1) {
    return(NULL)
  }

  concerto.table.query("SELECT id, login FROM EASI_admins ORDER BY login ASC")
}

fetchParticipantsInternal <- function(query, filters) {
  admin <- c.get("admin", T)
  if (!is.list(admin)) {
    return(NULL)
  }
  validColumns <- c(
    id = "p.id",
    initials = "p.initials",
    dateOfBirth = "p.dateOfBirth",
    gender = "p.gender",
    lastAssessmentDate = "p.lastAssessmentDate"
  )

  orderSql <- getOrderSql(query$order, validColumns)
  filterSql <- getFilterSql(filters)
  limitSql <- getLimitSql(query)
  permissionSql <- getAdminPermissionSql(admin, "p")
  searchStringSql <- getSearchStringSql(query$searchString)

  params <- list(
    admin_id = admin$id,
    admin_researchGroup = admin$researchGroup,
    orderSql = orderSql,
    limitSql = limitSql
  )

  collectionSql <- paste0(
    "SELECT p.*, a.login AS adminLogin FROM EASI_participants AS p
     LEFT JOIN EASI_admins as a ON a.id=p.admin_id
     WHERE ",
    filterSql,
    permissionSql,
    searchStringSql,
    " ORDER BY {{orderSql}} {{limitSql}}"
  )
  totalCountSql <- paste0(
    "SELECT COUNT(*) FROM EASI_participants AS p
      LEFT JOIN EASI_admins as a ON a.id=p.admin_id
      WHERE ",
    filterSql,
    permissionSql,
    searchStringSql
  )

  tryCatch(
    {
      collection <- concerto.table.query(collectionSql, params)
      totalCountResult <- concerto.table.query(totalCountSql, params)

      list(
        success = TRUE,
        collection = collection,
        totalCount = totalCountResult[1, 1]
      )
    },
    error = function(err) {
      concerto.log(paste("FetchParticipants error:", err$message))
      list(
        success = FALSE,
        error = err$message,
        collection = list(),
        totalCount = 0
      )
    }
  )
}

fetchSingleParticipant <- function(id) {
  admin <- c.get("admin", T)
  if (!is.list(admin)) {
    return(NULL)
  }
  permissionSql <- getAdminPermissionSql(admin, "p")
  params <- list(
    id = id,
    admin_id = admin$id,
    admin_researchGroup = admin$researchGroup
  )
  query <- paste0(
    "SELECT * FROM EASI_participants p ",
    "WHERE id='{{id}}'",
    permissionSql
  )
  participant <- concerto.table.query(
    query,
    params
  )
  if (nrow(participant) == 1) {
    as.list(participant)
  } else {
    NA
  }
}

fetchSingleParticipantByInitials <- function(initials) {
  admin <- c.get("admin", T)
  if (!is.list(admin)) {
    return(NULL)
  }
  permissionSql <- getAdminPermissionSql(admin, "p")
  params <- list(
    initials = initials,
    admin_id = admin$id,
    admin_researchGroup = admin$researchGroup
  )
  query <- paste0(
    "SELECT * FROM EASI_participants p ",
    "WHERE initials='{{initials}}'",
    permissionSql
  )
  participant <- concerto.table.query(
    query,
    params
  )
  if (nrow(participant) == 1) {
    as.list(participant)
  } else if (nrow(participant) > 1) {
    concerto.log("duplicate child rows")
    as.list(participant[1, ])
  } else {
    NA
  }
}

getAdminPermissionSql <- function(admin, alias = "") {
  prefix <- if (alias == "") "" else paste0(alias, ".")

  if (admin$type == 2) {
    # Group admin: own records OR records in the same research group
    return(paste0(
      " AND (",
      prefix, "admin_id = ", admin$id,
      " OR ",
      prefix, "researchGroup = '", admin$researchGroup, "')"
    ))
  }

  if (admin$type == 1) {
    # Super user: no restriction
    return("")
  }

  if (admin$type == 0) {
    # Regular admin: only own records
    return(paste0(
      " AND ",
      prefix, "admin_id = ", admin$id
    ))
  }

  stop("Unknown admin type")
}

getTestIterationSql <- function(iteration, alias = "") {
  iterationSql <- ""
  prefix <- if (alias == "") "" else paste0(alias, ".")

  if (iteration != "*") {
    iterationSql <- paste0(
      " AND (",
      prefix,
      "testIteration = ",
      iteration,
      ")"
    )
  }
  iterationSql
}

getSessionSelectionSql <- function(session, alias = "") {
  prefix <- if (alias == "") "" else paste0(alias, ".")
  if (session$selection == "all") {
    return("")
  }
  if (session$selection == "initial") {
    return(paste0(
      " AND ", prefix, "testIteration = 0"
    ))
  }
  if (session$selection == "retest") {
    return(paste0(
      " AND ", prefix, "testIteration = ", session$iteration
    ))
  }
  stop("Unknown session selection")
}

deleteParticipantsTransactions <- function(selection) {
  admin <- c.get("admin", T)
  if (!is.list(admin)) {
    return(NULL)
  }
  permissionSql <- getAdminPermissionSql(admin, "p")
  participantIds <- getParticipantIdsForSelection(selection, admin)
  if (length(participantIds) == 0) {
    return(NULL)
  }
  participantIdsSql <- paste0(as.numeric(participantIds), collapse = ",")
  testCodes <- concerto.table.query("SELECT code FROM EASI_tests")

  tryCatch(
    {
      id1 <- concerto.table.query("SELECT CONNECTION_ID() AS id")
      concerto.table.query("START TRANSACTION")
      for (testCode in testCodes$code) {
        if (is.na(testCode) || testCode == "") {
          next
        }
        sessionTable <- paste0(testCode, "_sessions")
        responseTable <- paste0(testCode, "_responses")
        scoreTable <- paste0(testCode, "_scores")

        # get sessions for these participants
        sessions <- concerto.table.query(
          paste0(
            "SELECT id FROM ", sessionTable,
            " WHERE participant_id IN (", participantIdsSql, ")"
          )
        )

        if (nrow(sessions) > 0) {
          sessionIdsSql <- paste0(sessions$id, collapse = ",")
          concerto.table.query(
            paste0(
              "DELETE FROM ", responseTable,
              " WHERE session_id IN (", sessionIdsSql, ")"
            )
          )
          concerto.table.query(
            paste0(
              "DELETE FROM ", scoreTable,
              " WHERE session_id IN (", sessionIdsSql, ")"
            )
          )

          concerto.table.query(
            paste0(
              "DELETE FROM ", sessionTable,
              " WHERE id IN (", sessionIdsSql, ")"
            )
          )
        } # end of if sessions > 0
      } # end of loop thru tests

      params <- list(
        admin_id = admin$id,
        admin_researchGroup = admin$researchGroup,
        ids = participantIdsSql
      )
      query <- paste0(
        "DELETE p FROM EASI_participants p ",
        "WHERE p.id IN ({{ids}})",
        permissionSql
      )
      concerto.table.query(query, params)
      id2 <- concerto.table.query("SELECT CONNECTION_ID() AS id")

      concerto.table.query("COMMIT")
    },
    error = function(e) {
      concerto.table.query("ROLLBACK")
      concerto.log(e, "deleteParticipants failed")
      stop(e)
    }
  )
  return(NULL)
}

bulkRecalculateScores <- function(query, filters) {
  admin <- c.get("admin", T)
  if (!is.list(admin)) {
    return(NULL)
  }
  participants <- fetchParticipantsInternal(query, filters)
  for (i in seq_len(nrow(participants))) {
    participant <- participants[i, ]
    result <- recalculateScores(participant)
  }
}

recalculateScores <- function(participant) {
  tests <- concerto$globals$easi$lib$getTests()
  compositesToRecalculate <- list()

  tryCatch(
    {
      for (i in seq_len(nrow(tests))) {
        test <- tests[i, ]
        testCode <- test$code
        scoringAlgo <- test$scoringAlgo

        if (is.na(testCode) || testCode == "") {
          next
        }
        sessionTable <- paste0(testCode, "_sessions")
        responseTable <- paste0(testCode, "_responses")
        itemsTable <- paste0(testCode, "_items")

        # get sessions for these participants
        sessions <- concerto.table.query(
          paste0(
            "SELECT * FROM ",
            sessionTable,
            " WHERE participant_id='{{id}}' and status = '2'"
          ),
          list(id = participant$id)
        )
        # No completed sessions for this test — move to next test
        if (is.null(sessions) || nrow(sessions) == 0) {
          next
        }
        items <- concerto.table.query(
          paste0(
            "SELECT * FROM ",
            itemsTable
          )
        )

        for (i in seq_len(nrow(sessions))) {
          session <- sessions[i, ]

          # test has been administered, update this one
          ageInYears <- concerto$globals$easi$lib$getAgeYears(participant$dateOfBirth, session$dateAssessment)
          participantMonths <- concerto$globals$easi$lib$getParticipantMonths(
            participant$dateOfBirth,
            session$dateAssessment
          )
          concerto.table.query("UPDATE {{sessionTable}} SET participantMonths='{{participantMonths}}' WHERE id='{{id}}'", list(
            sessionTable = sessionTable,
            participantMonths = participantMonths,
            id = session$id
          ))
          settings <- concerto$globals$easi$lib$getSettings(test, participant$id, participantMonths, ageInYears)
          if (concerto$globals$easi$lib$isValid(test$compositeGroup)) {
            alreadyAdded <- any(vapply(
              compositesToRecalculate,
              function(x) {
                x$compositeGroup == test$compositeGroup &&
                  x$testIteration == session$testIteration
              },
              logical(1)
            ))

            if (!alreadyAdded) {
              settings$sessionId <- session$id
              settings$discontinued <- session$discontinued
              settings$discontinueReason <- session$discontinueReason
              compositesToRecalculate[[length(compositesToRecalculate) + 1]] <- list(
                compositeGroup = test$compositeGroup,
                testIteration = session$testIteration,
                settings = settings
              )
            }
          }
          params <- list(
            sessionId = session$id
          )
          responses <- concerto.table.query(
            paste0(
              "SELECT * FROM ",
              responseTable,
              " WHERE session_id = {{sessionId}}"
            ),
            params
          )
          items$test <- test$code
          items$itemWeighting <- 1
          responses$test <- test$code
          scores <- concerto$globals$easi$lib$calcScores(responses, items, settings)
          if (is.null(scores)) {
            concerto.log("No scores returned from scoring module")
            scores <- list()
          } else {
            concerto$globals$easi$lib$updateScoreTable(test$code, session$id, participant$id, scores)
          }
        }
      }

      compositesToRecalculate <- unique(compositesToRecalculate)
      if (length(compositesToRecalculate) > 0) {
        for (composite in compositesToRecalculate) {
          if (composite$compositeGroup == "PRAXIS") {
            composite$settings$testIteration <- composite$testIteration
            scoringModuleName <- "EASI-scoring-composite"
            scoringResult <- concerto.test.run(scoringModuleName, list(
              settings = composite$settings,
              participant_id = participant$id,
              compositeGroup = composite$compositeGroup
            ))
          } else if (composite$compositeGroup == "REACTIVITY") {
            scoringModuleName <- "EASI-scoring-reactivity"
            scoringResult <- concerto.test.run(scoringModuleName, list(
              settings = composite$settings,
              participant_id = participant$id
            ))
          }
        }
      }
    },
    error = function(e) {
      concerto.log(e, "recalculate Scores failed")
      stop(e)
    }
  )
}


toggleArchivedParticipants <- function(selection) {
  admin <- c.get("admin", T)
  if (!is.list(admin)) {
    return(NULL)
  }

  permissionSql <- getAdminPermissionSql(admin, "p")
  params <- list(
    admin_id = admin$id,
    admin_researchGroup = admin$researchGroup
  )

  # for the inclusive case
  if (selection$mode == "allMatching") {
    query <- list(filters = selection$filters)
    filterSql <- getFilterSql(query)
    exclusionClause <- getExcludedIdsSql(selection$excludedIds, "p")

    query <- paste0(
      "UPDATE EASI_participants p SET archived=ABS(archived-1) ",
      "WHERE ",
      filterSql,
      exclusionClause,
      permissionSql
    )

    concerto.table.query(query, params)
    return(NULL)
  }

  # for the exclusive case
  ids <- paste0(
    as.numeric(names(selection$includedIds)),
    collapse = ","
  )

  params$ids <- ids
  query <- paste0(
    "UPDATE EASI_participants p SET archived=ABS(archived-1) ",
    "WHERE p.id IN ({{ids}})",
    permissionSql
  )
  concerto.table.query(query, params)
  return(NULL)
}

generateRandomId <- function() {
  id <- NULL
  while (T) {
    id <- paste0(sample(c(0:9, letters), 6, replace = T), collapse = "")
    result <- concerto.table.query(
      "SELECT COUNT(*) FROM EASI_participants WHERE customId='{{id}}'",
      list(id = id)
    )
    if (result[1, 1] == 0) {
      break
    }
  }

  id
}

addParticipant <- function(participant) {
  admin <- c.get("admin", T)
  if (!is.list(admin)) {
    return(NULL)
  }

  params <- participant
  params$admin_id <- admin$id
  params$customId <- generateRandomId()

  concerto.table.query(
    "
    INSERT INTO EASI_participants SET
    customId='{{customId}}',
    admin_id='{{admin_id}}',
    diagnosesSelected='[]',
    researchProjectSelected='[]'
    ",
    params
  )
  as.list(concerto.table.query(
    "SELECT * FROM EASI_participants WHERE customId='{{customId}}'",
    list(customId = params$customId)
  ))
}

createParticipant <- function(participant) {
  admin <- c.get("admin", T)
  if (!is.list(admin)) {
    return(NULL)
  }

  customId <- generateRandomId()
  demographicsToken <- generateRandomId()
  params <- list(
    customId = customId,
    dateOfBirth = participant$dateOfBirth,
    countryOfResidence = participant$countryOfResidence,
    admin_id = admin$id,
    gender = participant$gender,
    languageCode = participant$languageCode,
    diagnoses = participant$diagnoses,
    diagnosesSelected = participant$diagnosesSelected,
    valid = as.numeric(participant$valid == "true"),
    demographicsStatus = participant$demographicsStatus,
    demographicsToken = demographicsToken,
    initials = participant$initials,
    email = participant$email,
    assessmentReason = participant$assessmentReason,
    clinicalAssessmentReferrer = participant$clinicalAssessmentReferrer,
    researchProjectSelected = participant$researchProjectSelected,
    researchGroup = participant$researchGroup,
    # lastAssessmentDate = participant$lastAssessmentDate,
    archived = as.numeric(participant$archived == "true"),
    exportExclusion = as.numeric(participant$exportExclusion == "true")
  )
  concerto.table.query(
    "
    INSERT INTO EASI_participants
    SET
      customId='{{customId}}',
      dateOfBirth='{{dateOfBirth}}',
      countryOfResidence='{{countryOfResidence}}',
      admin_id='{{admin_id}}',
      gender='{{gender}}',
      languageCode='{{languageCode}}',
      diagnoses='{{diagnoses}}',
      diagnosesSelected='{{diagnosesSelected}}',
      valid='{{valid}}',
      demographicsStatus='{{demographicsStatus}}',
      demographicsToken='{{demographicsToken}}',
      initials='{{initials}}',
      email='{{email}}',
      assessmentReason='{{assessmentReason}}',
      clinicalAssessmentReferrer='{{clinicalAssessmentReferrer}}',
      researchProjectSelected='{{researchProjectSelected}}',
      researchGroup='{{researchGroup}}',
      lastAssessmentDate=NULL,
      archived='{{archived}}',
      exportExclusion='{{exportExclusion}}'
    ",
    params
  )


  idResult <- concerto.table.query(
    "SELECT LAST_INSERT_ID() AS id"
  )

  id <- idResult$id

  newParticipant <- concerto.table.query(
    "SELECT * FROM EASI_participants WHERE id='{{id}}'",
    list(id = id)
  )
  newParticipant <- as.list(newParticipant[1, ])

  autoNominate(newParticipant)
  sendParentEmail(newParticipant)
  return(newParticipant)
}

saveParticipant <- function(newParticipant) {
  admin <- c.get("admin", T)
  if (!is.list(admin)) {
    return(NULL)
  }

  currentParticipant <- concerto.table.query(
    "SELECT * FROM EASI_participants WHERE id='{{id}}'",
    newParticipant
  )
  if (
    nrow(currentParticipant) == 0 ||
      (admin$type == 0 && currentParticipant$admin_id != admin$id) ||
      (admin$type == 2 &&
        currentParticipant$admin_id != admin$id &&
        (is.na(currentParticipant$researchGroup) ||
          is.na(admin$researchGroup) ||
          currentParticipant$researchGroup != admin$researchGroup))
  ) {
    # not authorized
    concerto.log(paste0(
      "not authorized to access participant id: ",
      currentParticipant$id
    ))
    return(NULL)
  }

  params <- newParticipant

  # only admin can change exportExclusion
  if (admin$type != 1) {
    params$exportExclusion <- NULL
  }

  concerto.table.query("START TRANSACTION")

  tryCatch(
    {
      concerto.table.query(
        "
        UPDATE EASI_participants SET
        dateOfBirth='{{dateOfBirth}}',
        countryOfResidence='{{countryOfResidence}}',
        gender='{{gender}}',
        languageCode='{{languageCode}}',
        diagnoses='{{diagnoses}}',
        diagnosesSelected='{{diagnosesSelected}}',
        initials='{{initials}}',
        email=IF('{{email}}'='', NULL, '{{email}}'),
        demographicsToken='{{demographicsToken}}',
        assessmentReason='{{assessmentReason}}',
        clinicalAssessmentReferrer=IF('{{clinicalAssessmentReferrer}}'='', NULL, '{{clinicalAssessmentReferrer}}'),
        researchProjectSelected='{{researchProjectSelected}}',
        exportExclusion=IF('{{exportExclusion}}'='', exportExclusion, '{{exportExclusion}}'),
        valid=1
        WHERE id='{{id}}'",
        params
      )

      # if the participants bdate changes, recalc scores
      if (currentParticipant$dateOfBirth != newParticipant$dateOfBirth) {
        recalculateScores(newParticipant)
      }

      # Everything succeeded
      concerto.table.query("COMMIT")
    },
    error = function(e) {
      concerto.table.query("ROLLBACK")
      stop(e)
    }
  )

  newParticipant <- as.list(concerto.table.query(
    "SELECT * FROM EASI_participants WHERE id='{{id}}'",
    list(id = newParticipant$id)
  ))

  newParticipant
}

autoNominate <- function(participants) {
  if (is.list(participants)) {
    participants <- data.frame(participants, stringsAsFactors = F)
  }

  tests <- fetchAllTests()
  if (nrow(tests) > 0) {
    for (i in 1:nrow(tests)) {
      test <- tests[i, ]
      autoInvitationSessions <- data.frame()

      if (nrow(participants) > 0) {
        for (j in 1:nrow(participants)) {
          participant <- participants[j, ]
          ageInYears <- concerto$globals$easi$lib$getAgeYears(participant$dateOfBirth, Sys.Date())
          if ((test$code == "TPO") && (ageInYears < 4)) {
            next
          }
          token <- paste0(
            sample(c(letters, LETTERS, 0:9), replace = T),
            collapse = ""
          )
          concerto.table.query(
            "INSERT INTO {{testCode}}_sessions
               SET participant_id='{{participant_id}}',
               timeCreated=NOW(),
               testIteration=0,
               token='{{token}}',
               admin_id='{{admin_id}}'",
            list(
              testCode = test$code,
              participant_id = participant$id,
              token = token,
              admin_id = participant$admin_id
            )
          )

          session <- as.list(concerto.table.query(
            "
            SELECT session.*, participant.email, testIteration, participant.languageCode, '{{testCode}}' AS testCode, '{{testId}}' AS testId
            FROM {{testCode}}_sessions AS session
            LEFT JOIN EASI_participants AS participant ON participant.id=session.participant_id
            WHERE session.id='{{id}}'",
            list(
              testCode = test$code,
              testId = test$id,
              id = concerto.table.lastInsertId()
            )
          ))

          if (test$autoInvitationEmail == 1) {
            autoInvitationSessions <- rbind(
              autoInvitationSessions,
              data.frame(session, stringsAsFactors = F)
            )
          }
        }
        sendSessionEmail(autoInvitationSessions)
      }
    }
  }
}

fetchAllTests <- function() {
  admin <- c.get("admin", T)
  if (!is.list(admin)) {
    return(NULL)
  }

  titleTransCol <- concerto$globals$easi$lib$getTransCol(
    "EASI_tests",
    "title",
    language
  )
  tests <- concerto.table.query(
    "
    SELECT
    *,
    IFNULL({{titleTransCol}}, title) title_trans
    FROM EASI_tests ORDER BY orderIndex ASC",
    list(titleTransCol = titleTransCol)
  )
  tests
}

fetchTestSessions <- function(query) {
  admin <- c.get("admin", T)
  if (!is.list(admin)) {
    return(NULL)
  }

  sessions <- concerto.table.query(
    "SELECT * from {{testCode}}_sessions where participant_id = '{{participantId}}'",
    list(testCode = query$testCode, participantId = query$participantId)
  )
  collection <- sessions
}

fetchSessionMaxIteration <- function(participant_id) {
  tests <- fetchAllTests()

  sqlArray <- NULL
  for (i in 1:nrow(tests)) {
    test <- tests[i, ]

    sqlForThisTest <- concerto.table.insertParams(
      "
      SELECT IFNULL(testIteration, 0) AS testIteration
      FROM {{sessionTable}}
      WHERE participant_id = '{{participant_id}}'
        AND status <> 0
    ",
      list(
        sessionTable = paste0(test$code, "_sessions"),
        participant_id = participant_id
      )
    )

    sqlArray <- c(sqlArray, sqlForThisTest)
  }

  sqlAllSessions <- paste0(
    "SELECT IFNULL(MAX(testIteration), 0) AS maxTestIteration FROM (",
    paste0(sqlArray, collapse = " UNION ALL "),
    ") AS sessions"
  )

  result <- concerto.table.query(sqlAllSessions)

  maxTestIteration <- result$maxTestIteration[1]
}


fetchSessions <- function(query) {
  admin <- c.get("admin", T)
  if (!is.list(admin)) {
    return(NULL)
  }

  columns <- c(
    fullId = "fullId",
    testTitle = "testTitle",
    dateAssessment = "dateAssessment",
    timeStarted = "timeStarted",
    timeFinished = "timeFinished",
    status = "status"
  )

  orderSql <- getOrderSql(query$order, columns)
  limitSql <- getLimitSql(query)
  adminSql <- getAdminPermissionSql(admin, "p")
  iterationSql <- ""

  if (query$testIteration != "*") {
    iterationSql <- paste0(
      " AND (testIteration = ",
      query$testIteration,
      ")"
    )
  }

  statusSql <- ""

  if (query$status == "completed") {
    statusSql <- " AND s.status IN (2)"
  }

  titleTransCol <- concerto$globals$easi$lib$getTransCol(
    "EASI_tests",
    "title",
    language
  )
  testFilterSql <- ""

  if (query$testCode != "*") {
    testFilterSql <- "WHERE code = '{{testCode}}'"
  }


  tests <- concerto.table.query(
    paste0(
      "SELECT
      id,
      code,
      title,
      allowManualInvitationEmail,
      IFNULL({{titleTransCol}}, title) title_trans
    FROM EASI_tests ",
      testFilterSql
    ),
    list(
      titleTransCol = titleTransCol,
      testCode = query$testCode
    )
  )
  sqlArray <- NULL
  countSqlArray <- NULL

  for (i in seq_len(nrow(tests))) {
    test <- tests[i, ]

    params <- list(
      testId = test$id,
      testCode = test$code,
      testTitle = test$title,
      testTitle_trans = test$title_trans,
      allowManualInvitationEmail = test$allowManualInvitationEmail,
      sessionTable = paste0(test$code, "_sessions"),
      participant_id = query$participantId,
      iterationSql = iterationSql,
      statusSql = statusSql,
      adminSql = adminSql
    )


    sqlTest <- "
        SELECT
        s.id,
        CONCAT('{{testCode}}-', s.id) AS fullId,
        s.participant_id,
        s.participantMonths,
        s.dateAssessment,
        s.timeCreated,
        s.timeStarted,
        s.timeFinished,
        s.discontinued,
        IFNULL(testIteration, -1) AS testIteration,
        s.statusDescription COLLATE utf8_bin AS statusDescription,
        s.status,
        s.token COLLATE utf8_bin AS token,
        '{{testCode}}' AS testCode,
        '{{testId}}' AS testId,
        '{{testTitle}}' AS testTitle,
        '{{testTitle_trans}}' AS testTitle_trans,
        '{{allowManualInvitationEmail}}' AS allowManualInvitationEmail
        FROM {{sessionTable}} AS s
        WHERE s.participant_id='{{participant_id}}'
        {{statusSql}}
        {{iterationSql}}
        {{adminSql}}"

    sqlTestCount <- "
      SELECT
        s.id,
        '{{testCode}}' AS testCode
      FROM {{sessionTable}} AS s
      WHERE s.participant_id = '{{participant_id}}'
      {{statusSql}}
      {{iterationSql}}
      {{adminSql}}"
    sqlTestCount <- concerto.table.insertParams(sqlTestCount, params)
    sqlTest <- concerto.table.insertParams(sqlTest, params)
    sqlArray <- c(sqlArray, sqlTest)
    countSqlArray <- c(countSqlArray, sqlTestCount)
  }

  params <- list(
    testCodeFilter = query$testCode,
    orderSql = orderSql,
    limitSql = limitSql
  )
  sqlCollection <- paste0(
    "SELECT * FROM (",
    paste0(sqlArray, collapse = " UNION ALL "),
    ") AS tu
    ORDER BY testIteration ASC, {{orderSql}} {{limitSql}}"
  )
  tryCatch(
    {
      collection <- concerto.table.query(sqlCollection, params)
    },
    error = function(e) {
      concerto.log(e, "session query failed")
      stop(e)
    }
  )
  sqlTotalCount <- paste0(
    "SELECT COUNT(*)
    FROM (
    ",
    paste0(countSqlArray, collapse = " UNION ALL "),
    "
    ) AS tu"
  )
  totalCount <- concerto.table.query(sqlTotalCount, params)[1, 1]

  list(
    collection = collection,
    totalCount = totalCount
  )
}

processSessionRows <- function(session) {
  admin <- c.get("admin", T)
  if (!is.list(admin)) {
    return(NULL)
  }

  params <- list(
    admin_id = admin$id,
    batchId = session$batchId,
    externalSessionId = session$externalId,
    testCode = session$testCode,
    payload = session$rows
  )

  concerto.table.query(
    "
    INSERT INTO EASI_import_queue
    SET
      admin_id = '{{admin_id}}',
      batchId = '{{batchId}}',
      externalSessionId = '{{externalSessionId}}',
      testCode = '{{testCode}}',
      payload = '{{payload}}'
      ",
    params
  )


  concerto.log("going to getData")
  data <- getDataForProcessSessionRows(rows, admin$id)
  items <- data$items
  row <- rows[[1]]

  testCode <- toupper(trimws(row[["Test Code"]]))
  itemCodes <- vapply(
    rows,
    function(row) as.character(row[["Test Item Code"]]),
    character(1)
  )

  testCodeLower <- trimws(row[["Test Code"]])

  testCodeLower <- tolower(trimws(row[["Test Code"]]))

  hyperTestItemCode <- paste0(testCodeLower, "_hyper")
  hypoTestItemCode <- paste0(testCodeLower, "_hypo")
  hyperTestItemId <- getItemId(items, hyperTestItemCode)
  hypoTestItemId <- getItemId(items, hypoTestItemCode)

  isHyper <- grepl("_hyper_", itemCodes, ignore.case = TRUE)
  isHypo <- grepl("_hypo_", itemCodes, ignore.case = TRUE)

  hyperRows <- rows[isHyper]
  hypoRows <- rows[isHypo]

  regularRowIndices <- which(!(isHyper | isHypo))
  responses <- vector("list", length(regularRowIndices))

  for (i in seq_along(regularRowIndices)) {
    row <- rows[[regularRowIndices[i]]]
    itemCode <- row[["Test Item Code"]]
    value <- ""
    if (testCode == "SR") {
      value <- getSRReactivityValue(row[["Value"]])
    } else {
      value <- row[["Value"]]
    }

    skipped <- as.integer(
      tolower(trimws(row[["Skipped"]])) %in% "yes"
    )
    skipReason <- ""
    if (skipped == 1) {
      skipReason <- getSkipReason(row[["SkipReason"]])
    }

    status <- row[["Status"]]

    item <- items[items$itemId == itemCode, , drop = FALSE]

    if (nrow(item) != 1) {
      stop(paste("Unable to uniquely identify item:", itemCode))
    }

    item <- as.list(item)
    response <- list(
      item_id = item$id,
      skipped = skipped,
      status = status
    )
    # Do stuff to create response
    if (skipped == 0) {
      response$value <- value
    } else {
      response$skipReason <- skipReason
    }

    responses[[i]] <- response
  } # bottom of the for loop

  hypoResponse <- makeHypoItem(hypoRows, hypoTestItemId)
  if (length(hypoResponse) > 0) {
    responses[[length(responses) + 1]] <- hypoResponse
  }

  hyperResponse <- makeHyperItem(hyperRows, hyperTestItemId)
  if (length(hyperResponse) > 0) {
    responses[[length(responses) + 1]] <- hyperResponse
  }

  # now send everything to response processing
  childsAgeInYears <- concerto$globals$easi$lib$getAgeYears(data$participant$dateOfBirth, data$session$dateAssessment)
  ageFilteredItems <- concerto$globals$easi$lib$getAgeFilteredItems(childsAgeInYears, items)
  ageExcludedItemIds <- ageFilteredItems$ageExcludedItemIds
  selectedItems <- ageFilteredItems$selectedItems
  concerto.log(
    jsonlite::toJSON(responses, pretty = TRUE, auto_unbox = TRUE)
  )

  responseList <- concerto$globals$easi$responsesLib$createResponseList(responses, selectedItems, ageExcludedItemIds)

  # now create the sql
  responseTable <- paste0(testCode, "_responses")
  insertSql <- concerto$globals$easi$responsesLib$createSql(responseList, data$session$id, 1, responseTable, 1)
  concerto.log("here it the sql:")
  concerto.log(insertSql)
  # delete the old responses
  concerto.table.query("DELETE FROM {{responseTable}} WHERE session_id='{{session_id}}'", list(
    responseTable = responseTable,
    session_id = data$session$id
  ))

  # call the query to insert the new responses
  concerto.table.query(insertSql)
}

getItemId <- function(items, itemCode) {
  ids <- items$id[items$itemId == itemCode]

  if (length(ids) == 0) {
    return(NULL)
  }

  return(ids[[1]])
}

makeHypoItem <- function(hypoRows, hypoTestItemId) {
  if (length(hypoRows) == 0) {
    return(list())
  }
  hypoResponse <- hypoRows[[1]]

  value <- list(
    possible = as.character(hypoResponse[["Value"]])
  )
  skipped <- as.integer(
    tolower(trimws(hypoResponse[["Skipped"]])) %in% "yes"
  )
  # TODO All hypo/hyper items are required so really skipped should always be 0 and skipReason null
  response <- list(
    item_id = hypoTestItemId,
    skipped = skipped,
    status = hypoResponse[["Status"]],
    value = value
  )
}

makeHyperItem <- function(hyperRows, hyperTestItemId) {
  if (length(hyperRows) == 0) {
    return(list())
  }
  itemCodes <- vapply(
    hyperRows,
    function(x) x[["Test Item Code"]],
    character(1)
  )

  mildRow <- hyperRows[[which(grepl("mild", itemCodes))[1]]]
  strongRow <- hyperRows[[which(grepl("strong", itemCodes))[1]]]

  value <- list(
    mild = as.character(mildRow[["Value"]]),
    strong = as.character(strongRow[["Value"]])
  )

  skipped <- as.integer(
    tolower(trimws(mildRow[["Skipped"]])) %in% "yes"
  )
  # TODO All hypo/hyper items are required so really skipped should always be 0 and skipReason null
  response <- list(
    item_id = hyperTestItemId,
    skipped = skipped,
    status = mildRow[["Status"]],
    value = value
  )
}

getSRReactivityValue <- function(value) {
  normalized <- tolower(trimws(as.character(value)))

  switch(normalized,
    "none" = list(strong = "0", mild = "0"),
    "mild" = list(strong = "0", mild = "1"),
    "strong" = list(strong = "1", mild = "0"),
    stop(paste("Invalid SR reactivity value:", value))
  )
}

getSkipReason <- function(reasonString) {
  reasons <- list(
    "discontinued: exceeded ability" = list(
      label = "remaining_exceeded",
      value = "exceeded"
    ),
    "discontinued: hyperreactivity" = list(
      label = "hyperreactivity",
      value = "hyperreactivity"
    ),
    "discontinued: other reason" = list(
      label = "other_reason",
      value = "other"
    ),
    "other reason" = list(
      label = "other_reason",
      value = "other"
    ),
    "too difficult" = list(
      label = "item_exceeded",
      value = "exceeded"
    ),
    "exceeded ability" = list(
      label = "remaining_exceeded",
      value = "exceeded"
    ),
    "hyperreactivity" = list(
      label = "hyperreactivity",
      value = "hyperreactivity"
    )
  )

  key <- tolower(trimws(reasonString))
  reason <- reasons[[key]]

  if (is.null(reason)) {
    stop(paste("Unknown discontinue or skip reason:", reasonString))
  }

  return(reason)
}

getDataForProcessSessionRows <- function(rows, adminId) {
  tryCatch(
    {
      # use the first row to get data for the session
      row <- rows[[1]]
      childId <- row[["Child Id"]]
      initials <- paste0(
        substr(childId, 1, 3),
        substr(childId, nchar(childId), nchar(childId))
      )
      sessionId <- row[["Session Id"]]
      dateOfBirth <- row[["Date of Birth"]]
      testCode <- toupper(trimws(row[["Test Code"]]))
      discontinued <- row[["Discontinued"]]
      discontinueReason <- row[["Discontinue Reason"]]
      dateAssessment <- row[["Test Date"]]

      concerto.table.query("START TRANSACTION")
      # Get the participant
      participant <- fetchSingleParticipantByInitials(initials)
      if (is.na(participant)) {
        params <- list(
          initials = initials,
          dateOfBirth = dateOfBirth,
          countryOfResidence = "United States of America (the)",
          gender = "Female",
          languageCode = "en",
          email = "foo@msn.com",
          admin_id = adminId,
          customId = childId
        )

        concerto.table.query(
          "
            INSERT INTO EASI_participants SET
              customId = '{{customId}}',
              admin_id = '{{admin_id}}',
              initials = '{{initials}}',
              dateOfBirth = '{{dateOfBirth}}',
              countryOfResidence = '{{countryOfResidence}}',
              gender = '{{gender}}',
              valid = 1,
              languageCode = '{{languageCode}}',
              email = '{{email}}',
              diagnosesSelected = '[]',
              researchProjectSelected = '[]'
            ",
          params
        )
        participant <- fetchSingleParticipantByInitials(initials)
      }

      # get the session
      query <- list(
        participantId = participant$id,
        testCode = testCode
      )
      sessions <- fetchTestSessions(query)
      session <- sessions[which(sessions$externalSessionId == sessionId), , drop = FALSE]
      session <- if (nrow(session) > 0) {
        as.list(session[1, ])
      } else {
        NULL
      }

      if (is.null(session)) {
        testIteration <- max(
          c(-1L, sessions$testIteration),
          na.rm = TRUE
        ) + 1L

        itemsCompleted <- length(rows) - sum(vapply(
          rows,
          function(row) {
            isTRUE(row[["Skipped"]] == "1") &&
              !isTRUE(
                tolower(trimws(row[["SkipReason"]])) == "too difficult"
              )
          },
          logical(1)
        ))

        participantMonths <- concerto$globals$easi$lib$getParticipantMonths(dateOfBirth, dateAssessment)

        discontinueReason <- ""
        if (isTRUE(discontinued == 1)) {
          discontinueReason <- getSkipReason(discontinueReason)
        }

        params <- list(
          sessionTable = paste0(testCode, "_sessions"),
          admin_id = adminId,
          participant_id = participant$id,
          participantMonths = participantMonths,
          dateAssessment = dateAssessment,
          status = 2,
          token = paste0(
            sample(c(letters, LETTERS, 0:9), replace = TRUE),
            collapse = ""
          ),
          testIteration = testIteration,
          discontinued = as.integer(discontinued),
          discontinueReason = discontinueReason,
          externalSessionId = sessionId,
          itemsCompleted = itemsCompleted
        )
        concerto.table.query(
          "
            INSERT INTO {{sessionTable}} SET
              participant_id = '{{participant_id}}',
              admin_id = '{{admin_id}}',
              timeCreated = NOW(),
              timeStarted = NOW(),
              timeFinished = NOW(),
              dateAssessment = '{{dateAssessment}}',
              participantMonths = '{{participantMonths}}',
              statusDescription = 'Submitted',
              status = '{{status}}',
              token = '{{token}}',
              testIteration = '{{testIteration}}',
              discontinued = '{{discontinued}}',
              discontinueReason = NULLIF('{{discontinueReason}}', ''),
              externalSessionId = '{{externalSessionId}}',
              itemsCompleted = '{{itemsCompleted}}'
            ",
          params
        )
        session <- concerto.table.query(
          "
            SELECT *
            FROM {{sessionTable}}
            WHERE externalSessionId = '{{externalSessionId}}'
              AND participant_id = '{{participant_id}}'
            ",
          params
        )
        session <- as.list(session[1, , drop = FALSE])
      }
      # now get the test items
      itemTable <- paste0(testCode, "_items")
      items <- concerto.table.query(
        paste0("
          SELECT
          * from {{itemTable}}
          WHERE enabled=1"),
        list(
          itemTable = itemTable
        )
      )

      concerto.table.query("COMMIT")
      list(
        participant = participant,
        session = session,
        items = items
      )
    },
    error = function(e) {
      concerto.table.query("ROLLBACK")
      concerto.log(conditionMessage(e), "my life is ruined")
      stop(e)
    }
  )
}


addSession <- function(session) {
  admin <- c.get("admin", T)
  if (!is.list(admin)) {
    return(NULL)
  }

  # participant check
  participant <- concerto.table.query(
    "SELECT * FROM EASI_participants WHERE id='{{id}}'",
    list(id = session$participant_id)
  )
  if (
    nrow(participant) == 0 ||
      (admin$type == 0 && participant$admin_id != admin$id) ||
      (admin$type == 2 &&
        participant$admin_id != admin$id &&
        (is.na(participant$researchGroup) ||
          is.na(admin$researchGroup) ||
          participant$researchGroup != admin$researchGroup))
  ) {
    concerto.log(paste0(
      "not authorized to access participant id: ",
      participant$id
    ))
    return(NULL)
  }

  # test check
  test <- concerto.table.query(
    "SELECT * FROM EASI_tests WHERE code='{{testCode}}'",
    list(testCode = session$testCode)
  )
  if (nrow(test) == 0) {
    concerto.log(paste0("no test with code: ", session$testCode))
    return(NULL)
  }

  # nomination token
  token <- paste0(sample(c(letters, LETTERS, 0:9), replace = T), collapse = "")

  concerto.table.query(
    "INSERT INTO {{testCode}}_sessions
      SET participant_id='{{participant_id}}',
      timeCreated=NOW(),
      token='{{token}}',
      admin_id='{{admin_id}}',
      testIteration='{{testIteration}}'",
    list(
      testCode = session$testCode,
      participant_id = session$participant_id,
      token = token,
      admin_id = admin$id,
      testIteration = session$testIteration
    )
  )
  session <- as.list(concerto.table.query(
    "SELECT session.*, participant.email, participant.languageCode,
    '{{testCode}}' AS testCode, '{{testId}}' AS testId
    FROM {{testCode}}_sessions AS session
    LEFT JOIN EASI_participants AS participant ON participant.id=session.participant_id
    WHERE session.id='{{id}}'",
    list(
      testCode = session$testCode,
      testId = test$id,
      id = concerto.table.lastInsertId()
    )
  ))

  if (test$autoInvitationEmail == 1) {
    sendSessionEmail(session)
  }
  session
}

deleteSessions <- function(ids) {
  admin <- c.get("admin", T)
  if (!is.list(admin)) {
    return(NULL)
  }

  for (testCode in ls(ids)) {
    # test check
    test <- concerto.table.query(
      "SELECT * FROM EASI_tests WHERE code='{{testCode}}'",
      list(testCode = testCode)
    )
    if (nrow(test) == 0) {
      concerto.log(paste0("no test with code: ", testCode))
      return(NULL)
    }

    sessionTable <- paste0(testCode, "_sessions")
    idsSql <- paste0(as.numeric(ids[[testCode]]), collapse = ",")
    params <- list(
      ids = idsSql,
      admin_id = admin$id,
      admin_researchGroup = admin$researchGroup,
      sessionTable = sessionTable
    )
    if (admin$type == 1) {
      sql <- paste0("DELETE FROM {{sessionTable}} WHERE id IN ({{ids}})")
    }
    if (admin$type == 2) {
      sql <- paste0(
        "
        DELETE s FROM {{sessionTable}} AS s
        LEFT JOIN EASI_participants AS p ON p.id=s.participant_id
        WHERE s.id IN ({{ids}}) AND (p.admin_id='{{admin_id}}' OR p.researchGroup='{{admin_researchGroup}}')"
      )
    }
    if (admin$type == 0) {
      sql <- paste0(
        "
        DELETE s FROM {{sessionTable}} AS s
        LEFT JOIN EASI_participants AS p ON p.id=s.participant_id
        WHERE s.id IN ({{ids}}) AND p.admin_id='{{admin_id}}'"
      )
    }
    concerto.table.query(sql, params)
  }
}

fetchScores <- function(query) {
  admin <- c.get("admin", T)
  if (!is.list(admin)) {
    return(NULL)
  }

  permissionSql <- getAdminPermissionSql(admin, "p")
  params <- list(
    id = query$participantId
  )

  participantQuery <- paste0("
    SELECT p.id
    FROM EASI_participants AS p
    LEFT JOIN EASI_admins AS a
      ON a.id = p.admin_id
    WHERE p.id = {{id}}", permissionSql)
  participants <- concerto.table.query(participantQuery, params)

  if (nrow(participants) == 0) {
    return(NULL)
  }

  tests <- fetchAllTests()
  filteredTests <- NULL

  sqlArray <- NULL
  for (i in 1:nrow(tests)) {
    test <- tests[i, ]

    if (
      query$allTests == 0 &&
        (!is.list(query$tests) ||
          !test$id %in% ls(query$tests) ||
          query$tests[[as.character(test$id)]] != 1)
    ) {
      next
    }
    filteredTests <- rbind(filteredTests, test)

    iterationSql <- ""

    if (query$testIteration != "*") {
      iterationSql <- paste0(
        " AND (testIteration = ",
        query$testIteration,
        ")"
      )
    }
    params <- list(
      scoresTable = paste0(test$code, "_scores"),
      sessionsTable = paste0(test$code, "_sessions"),
      admin_id = admin$id,
      admin_researchGroup = admin$researchGroup,
      adminType = admin$type,
      participant_id = query$participantId,
      testCode = test$code,
      testTitle = test$title,
      scorableStimItems = test$scorableStimItems,
      testTitle_trans = test$title_trans,
      hiddenScores = test$hiddenScores,
      iterationSql = iterationSql
    )

    sql <- "
      (SELECT
      score.id,
      score.name COLLATE utf8_bin AS name,
      score.value,
      '{{testCode}}' AS testCode,
      '{{testTitle}}' AS testTitle,
      '{{testTitle_trans}}' AS testTitle_trans,
      CAST(NULLIF('{{scorableStimItems}}', '') AS UNSIGNED) AS scorableStimItems,
      score.timeCreated,
      score.session_id,
      session.testIteration,
      session.itemsCompleted,
      session.participantMonths,
      IFNULL(admin.login, 'Unknown') AS admin_login
      FROM {{scoresTable}} AS score
      LEFT JOIN {{sessionsTable}} AS session ON session.id = score.session_id
      LEFT JOIN EASI_admins AS admin ON session.admin_id = admin.id
      WHERE score.participant_id = '{{participant_id}}'
      AND session.status = 2
      {{iterationSql}}
      )
      "
    sql <- concerto.table.insertParams(sql, params)
    sqlArray <- c(sqlArray, sql)
  }

  praxisSql <- "
    (
    SELECT
    score.id,
    score.name COLLATE utf8_bin AS name,
    score.value,
    'PRAXIS' AS testCode,
    'Praxis Composite' AS testTitle,
    'Praxis Composite' AS testTitle_trans,
    NULL AS scorableStimItems,
    score.timeCreated,
    NULL AS session_id,
    NULL AS testIteration,
    NULL AS itemsCompleted,
    NULL AS participantMonths,
    NULL AS admin_login
    FROM PRAXIS_scores AS score
    WHERE participant_id='{{participant_id}}'
    {{iterationSql}}
    )
    "

  praxisSql <- concerto.table.insertParams(
    praxisSql,
    list(participant_id = query$participantId, iterationSql = iterationSql)
  )
  sqlArray <- c(sqlArray, praxisSql)

  iterationSql <- getTestIterationSql(query$testIteration, "score")
  reactivitySql <- "
    SELECT
    score.id,
    score.trait,
    score.rating,
    score.testCode,
    COALESCE(test.title, 'Overall') AS testTitle,
    score.timeCreated,
    NULL AS session_id,
    NULL AS participantMonths,
    NULL AS admin_login
    FROM reactivity_scores AS score
    LEFT JOIN EASI_tests AS test ON test.code=score.testCode
    WHERE participant_id='{{participant_id}}'
    {{iterationSql}}
    "

  reactivitySql <- concerto.table.insertParams(
    reactivitySql,
    list(participant_id = query$participantId, iterationSql = iterationSql)
  )

  testsSelected <- length(sqlArray) > 0


  # collection
  collection <- NULL
  if (testsSelected) {
    sqlCollection <- paste0(
      "SELECT *, UNIX_TIMESTAMP(timeCreated) AS timestamp FROM (",
      paste0(sqlArray, collapse = " UNION ALL"),
      ") AS tu
      ORDER BY timeCreated ASC"
    )
    collection <- concerto.table.query(sqlCollection)
    reactivityScores <- concerto.table.query(reactivitySql)
  }

  list(
    collection = collection,
    reactivityCollection = reactivityScores,
    tests = filteredTests
  )
}

fetchSessionScores <- function(testCode, sessionId) {
  admin <- c.get("admin", T)
  if (!is.list(admin)) {
    return(NULL)
  }

  test <- concerto.table.query(
    "SELECT * FROM EASI_tests WHERE code='{{testCode}}'",
    list(testCode = testCode)
  )
  if (nrow(test) == 0) {
    stop("invalid test")
  }

  params <- list(
    testCode = testCode,
    testTitle_trans = test$title,
    admin_id = admin$id,
    session_id = sessionId,
    admin_type = admin$type,
    admin_researchGroup = admin$researchGroup,
    hiddenScores = test$hiddenScores
  )

  sql <- "
    SELECT
        score.id,
        score.name COLLATE utf8_bin AS name,
        score.value,
        '{{testCode}}' AS testCode,
        '{{testTitle}}' AS testTitle,
        '{{testTitle_trans}}' AS testTitle_trans,
        UNIX_TIMESTAMP(score.timeCreated) AS timestamp,
        score.session_id,
        session.participantMonths
    FROM {{testCode}}_scores AS score
    LEFT JOIN {{testCode}}_sessions AS session
        ON session.id = score.session_id
    LEFT JOIN EASI_participants AS participant
        ON session.participant_id = participant.id
    WHERE session.id = '{{session_id}}'
        AND (
            '{{admin_type}}' = '2'
            OR participant.admin_id = '{{admin_id}}'
            OR (
                '{{admin_type}}' = '1'
                AND participant.researchGroup = '{{admin_researchGroup}}'
            )
        )
        AND (
            '{{hiddenScores}}' = ''
            OR !JSON_CONTAINS(
                '{{hiddenScores}}',
                JSON_QUOTE(score.name)
            )
        )
    ORDER BY score.timeCreated ASC
"

  collection <- concerto.table.query(sql, params)

  list(
    collection = collection
  )
}

fetchSessionResponses <- function(testCode, sessionId) {
  admin <- c.get("admin", T)
  if (!is.list(admin)) {
    return(NULL)
  }

  test <- concerto.table.query(
    "SELECT * FROM EASI_tests WHERE code='{{testCode}}'",
    list(testCode = testCode)
  )
  if (nrow(test) == 0) {
    stop("invalid test")
  }

  itemTable <- paste0(testCode, "_items")

  auditLabelTransCol <- concerto$globals$easi$lib$getTransCol(
    itemTable,
    "auditLabel",
    language
  )
  optionLabel1TransCol <- concerto$globals$easi$lib$getTransCol(
    itemTable,
    "optionLabel1",
    language
  )
  optionLabel2TransCol <- concerto$globals$easi$lib$getTransCol(
    itemTable,
    "optionLabel2",
    language
  )
  optionLabel3TransCol <- concerto$globals$easi$lib$getTransCol(
    itemTable,
    "optionLabel3",
    language
  )
  optionLabel4TransCol <- concerto$globals$easi$lib$getTransCol(
    itemTable,
    "optionLabel4",
    language
  )
  optionLabel5TransCol <- concerto$globals$easi$lib$getTransCol(
    itemTable,
    "optionLabel5",
    language
  )

  params <- list(
    itemTable = itemTable,
    testCode = testCode,
    admin_id = admin$id,
    session_id = sessionId,
    admin_researchGroup = admin$researchGroup,
    admin_type = admin$type,
    auditLabelTransCol = auditLabelTransCol,
    optionLabel1TransCol = optionLabel1TransCol,
    optionLabel2TransCol = optionLabel2TransCol,
    optionLabel3TransCol = optionLabel3TransCol,
    optionLabel4TransCol = optionLabel4TransCol,
    optionLabel5TransCol = optionLabel5TransCol
  )

  sql <- "
    SELECT
    response.*,
    item.auditLabel,
    item.stimulusId,
    IFNULL(item.{{auditLabelTransCol}}, item.auditLabel) auditLabel_trans,
    CASE
    WHEN response.value COLLATE utf8_bin = item.optionValue1 COLLATE utf8_bin THEN IFNULL(item.{{optionLabel1TransCol}}, item.optionLabel1)
    WHEN response.value COLLATE utf8_bin = item.optionValue2 COLLATE utf8_bin THEN IFNULL(item.{{optionLabel2TransCol}}, item.optionLabel2)
    WHEN response.value COLLATE utf8_bin = item.optionValue3 COLLATE utf8_bin THEN IFNULL(item.{{optionLabel3TransCol}}, item.optionLabel3)
    WHEN response.value COLLATE utf8_bin = item.optionValue4 COLLATE utf8_bin THEN IFNULL(item.{{optionLabel4TransCol}}, item.optionLabel4)
    WHEN response.value COLLATE utf8_bin = item.optionValue5 COLLATE utf8_bin THEN IFNULL(item.{{optionLabel5TransCol}}, item.optionLabel5)
    END label_trans
    FROM {{testCode}}_responses AS response
    LEFT JOIN {{testCode}}_sessions AS session ON session.id=response.session_id
    LEFT JOIN EASI_participants AS participant ON session.participant_id=participant.id
    LEFT JOIN {{itemTable}} AS item ON item.id=response.item_id
    WHERE response.session_id='{{session_id}}' AND
    item.excludeFromScoring=0 AND
    ('{{admin_type}}'=1 OR participant.admin_id='{{admin_id}}' OR ('{{admin_type}}'=2 AND participant.researchGroup='{{admin_researchGroup}}'))
    ORDER BY response.timeCreated
    "
  collection <- concerto.table.query(sql, params)

  list(
    collection = collection
  )
}

fetchDemographics <- function(participantId) {
  admin <- c.get("admin", T)
  if (!is.list(admin)) {
    return(NULL)
  }

  labelTransCol <- concerto$globals$easi$lib$getTransCol(
    "EASI_demographics_fields",
    "label",
    language
  )
  demog <- concerto.table.query(
    "
    SELECT
    *,
    IFNULL({{labelTransCol}}, label) label_trans
    FROM EASI_demographics_fields_responses AS response
    LEFT JOIN EASI_demographics_fields AS field ON field.id=response.field_id
    LEFT JOIN EASI_participants AS participant ON response.participant_id=participant.id
    WHERE participant.id='{{p_pid}}' AND
    ('{{admin_type}}'=1 OR participant.admin_id='{{admin_id}}' OR ('{{admin_type}}'=2 AND participant.researchGroup='{{admin_researchGroup}}'))
    ",
    list(
      p_pid = participantId,
      admin_researchGroup = admin$researchGroup,
      admin_type = admin$type,
      admin_id = admin$id,
      labelTransCol = labelTransCol
    )
  )

  demog
}


sendSessionEmail <- function(session) {
  admin <- c.get("admin", T)
  if (!is.list(admin)) {
    return(NULL)
  }

  # send test invitation
  concerto.test.run(
    "EASI-email-invitation",
    list(
      sessions = session
    )
  )
}

isValidEmail <- function(email) {
  grepl(
    "\\<[A-Z0-9._%+-]+@[A-Z0-9.-]+\\.[A-Z]{2,}\\>",
    as.character(email),
    ignore.case = TRUE
  )
}

isValidJson <- function(json) {
  tryCatch(
    {
      fromJSON(json)
      T
    },
    error = function(e) {
      F
    }
  )
}

importParticipant <- function(params) {
  admin <- c.get("admin", T)
  if (!is.list(admin)) {
    return(NULL)
  }

  content <- params$content
  writeLines(content, "import.csv")

  csv <- tryCatch(
    {
      read.csv("import.csv")
    },
    error = function(e) {
      NULL
    }
  )
  if (is.null(csv)) {
    return(list(
      messages = list(c.trans("csv_client_validation_invalid")),
      num = 0
    ))
  }

  response <- list(
    messages = list(),
    num = nrow(csv)
  )

  success <- T
  # required cols
  reqCols <- c(
    "initials",
    "dateOfBirth",
    "gender",
    "countryOfResidence",
    "languageCode",
    "email",
    "diagnoses",
    "diagnosesSelected",
    "assessmentReason",
    "clinicalAssessmentReferrer",
    "researchProjectSelected",
    "autoDemographicsInvite"
  )
  for (reqCol in reqCols) {
    if (!reqCol %in% colnames(csv)) {
      msg <- paste0(c.trans("csv_client_validation_columns_missing"), reqCol)
      response$messages <- append(response$messages, msg)
      success <- F
    }
  }
  if (!success) {
    return(response)
  }

  if (nrow(csv) > 0) {
    for (i in 1:nrow(csv)) {
      row <- csv[i, ]

      # dateOfBirth
      valid <- !is.na(as.Date(row$dateOfBirth, format = "%Y-%m-%d"))
      if (!valid) {
        msg <- paste0(c.trans("csv_client_validation_invalid_dob"), i + 1)
        response$messages <- append(response$messages, msg)
        success <- F
      }

      # countryOfResidence
      valid <- nchar(as.character(row$countryOfResidence)) <= 64
      if (!valid) {
        msg <- paste0(c.trans("csv_client_validation_invalid_country"), i + 1)
        response$messages <- append(response$messages, msg)
        success <- F
      }

      # gender
      valid <- nchar(as.character(row$gender)) <= 64
      if (!valid) {
        msg <- paste0(c.trans("csv_client_validation_invalid_gender"), i + 1)
        response$messages <- append(response$messages, msg)
        success <- F
      }

      # languageCode
      valid <- nchar(as.character(row$languageCode)) <= 32
      if (!valid) {
        msg <- paste0(
          c.trans("csv_client_validation_invalid_language_code"),
          i + 1
        )
        response$messages <- append(response$messages, msg)
        success <- F
      }

      # initials
      valid <- nchar(as.character(row$initials)) <= 4
      if (!valid) {
        msg <- paste0(c.trans("csv_client_validation_invalid_initials"), i + 1)
        response$messages <- append(response$messages, msg)
        success <- F
      }

      # email
      valid <- row$email == "" || isValidEmail(row$email)
      if (!valid) {
        msg <- paste0(c.trans("csv_client_validation_invalid_email"), i + 1)
        response$messages <- append(response$messages, msg)
        success <- F
      }
      valid <- nchar(as.character(row$email)) <= 128
      if (!valid) {
        msg <- paste0(
          c.trans("csv_client_validation_invalid_email_length"),
          i + 1
        )
        response$messages <- append(response$messages, msg)
        success <- F
      }

      # diagnoses
      valid <- row$diagnoses %in% c(0, 1)
      if (!valid) {
        msg <- paste0(c.trans("csv_client_validation_invalid_diagnoses"), i + 1)
        response$messages <- append(response$messages, msg)
        success <- F
      }

      # diagnosesSelected
      valid <- isValidJson(as.character(row$diagnosesSelected))
      if (!valid) {
        msg <- paste0(
          c.trans("csv_client_validation_invalid_diagnoses_selected"),
          i + 1
        )
        response$messages <- append(response$messages, msg)
        success <- F
      }

      # assessmentReason
      valid <- nchar(as.character(row$assessmentReason)) <= 128
      if (!valid) {
        msg <- paste0(
          c.trans("csv_client_validation_invalid_assessment_reason"),
          i + 1
        )
        response$messages <- append(response$messages, msg)
        success <- F
      }

      # clinicalAssessmentReferrer
      valid <- nchar(as.character(row$clinicalAssessmentReferrer)) <= 128
      if (!valid) {
        msg <- paste0(
          c.trans("csv_client_validation_clinical_assessment_referrer"),
          i + 1
        )
        response$messages <- append(response$messages, msg)
        success <- F
      }

      # researchProjectSelected
      valid <- isValidJson(as.character(row$researchProjectSelected))
      if (!valid) {
        msg <- paste0(
          c.trans("csv_client_validation_research_project_selected"),
          i + 1
        )
        response$messages <- append(response$messages, msg)
        success <- F
      }

      # autoDemographicsInvite
      valid <- row$autoDemographicsInvite %in% c(0, 1)
      if (!valid) {
        msg <- paste0(
          c.trans("csv_client_validation_invalid_auto_demographics_invite"),
          i + 1
        )
        response$messages <- append(response$messages, msg)
        success <- F
      }
    }
  } else {
    msg <- "No data"
    response$messages <- append(response$messages, msg)
    success <- F
  }

  if (success) {
    csv[, "admin_id"] <- admin$id
    csv[, "customId"] <- NULL
    csv[, "demographicsToken"] <- NULL

    for (i in 1:nrow(csv)) {
      csv[i, "customId"] <- generateRandomId()
      csv[i, "demographicsToken"] <- generateRandomId()

      concerto.table.query(
        "
        INSERT INTO EASI_participants SET
        dateOfBirth='{{dateOfBirth}}',
        countryOfResidence='{{countryOfResidence}}',
        gender='{{gender}}',
        languageCode='{{languageCode}}',
        diagnoses='{{diagnoses}}',
        diagnosesSelected='{{diagnosesSelected}}',
        initials='{{initials}}',
        email='{{email}}',
        demographicsToken='{{demographicsToken}}',
        assessmentReason='{{assessmentReason}}',
        clinicalAssessmentReferrer='{{clinicalAssessmentReferrer}}',
        researchProjectSelected='{{researchProjectSelected}}',
        valid=1,
        customId='{{customId}}',
        admin_id='{{admin_id}}'",
        csv[i, ]
      )
      csv[i, "id"] <- concerto.table.lastInsertId()
    }
    autoNominate(csv)

    if (csv[i, "autoDemographicsInvite"] == 1) {
      sendParentEmail(csv)
    }
  }

  response
}

sendParentEmail <- function(participants) {
  # sending emails in batches, separate batch for each language code
  languageCodes <- unique(participants$languageCode)

  for (languageCode in languageCodes) {
    if (is.list(participants)) {
      participantsSubset <- participants
    } else {
      participantsSubset <- participants[
        participants$languageCode == languageCode,
      ]
    }

    concerto.test.run(
      "EASI-email-demographics",
      list(
        participants = participantsSubset
      )
    )
  }
}

createLoginToken <- function(admin, token) {
  expiryTime <- NULL
  if (!is.na(admin)) {
    # create new token
    repeat {
      if (is.null(token)) {
        token <- paste0(sample(c(letters, 0:9), 128, replace = T), collapse = "")
      }
      result <- concerto.table.query(
        "SELECT * FROM EASI_admin_tokens WHERE token='{{token}}'",
        list(token = token)
      )
      if (nrow(result) == 0) {
        break
      }
    }
    expiryTime <- Sys.time() + (3 * 3600)
    expiryTimeDb <- format(expiryTime, "%Y-%m-%d %H:%M:%S")
    expiryTimeIso <- format(expiryTime, "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")
    concerto.table.query(
      "INSERT INTO EASI_admin_tokens SET admin_id='{{id}}', token='{{token}}', expiryTime='{{expiryTime}}'",
      list(id = admin$id, token = token, expiryTime = expiryTimeDb)
    )
  }
  list(token = token, expiryTime = expiryTimeIso)
}

getAdminFromToken <- function(token) {
  # TODO: login to cognito with refresh token, validate it's validity

  result <- concerto.table.query(
    "SELECT * FROM EASI_admin_tokens WHERE token='{{token}}' AND expiryTime > NOW()",
    list(token = token)
  )
  if (nrow(result) == 0) {
    list(admin = NULL, token = NULL, expiryTime = NULL)
  } else {
    expiryTime <- Sys.time() + (3 * 3600)
    expiryTimeDb <- format(expiryTime, "%Y-%m-%d %H:%M:%S")
    expiryTimeIso <- format(expiryTime, "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")
    expiryTimeFormatted <- format(expiryTime, "%Y-%m-%d %H:%M:%S")
    concerto.table.query(
      "UPDATE EASI_admin_tokens SET expiryTime='{{expiryTime}}' WHERE id='{{id}}'",
      list(id = result$id, expiryTime = expiryTimeDb)
    )
    admin <- as.list(concerto.table.query(
      "
      SELECT
      id,
      login,
      type,
      researchGroup,
      email,
      name,
      gender,
      cohort,
      expirationDate,
      profession,
      country,
      usergroup,
      highestDegree,
      languageCode
      FROM EASI_admins WHERE id='{{id}}'",
      list(id = result$admin_id)
    ))

    list(admin = admin, token = token, expiryTime = expiryTimeIso)
  }
}

getTherapists <- function(PaginationToken, Filter) {
  # library("paws")
  # library("paws.security.identity")
  # getEnvOrFail("AWS_ACCESS_KEY_ID")
  # getEnvOrFail("AWS_SECRET_ACCESS_KEY")
  # getEnvOrFail("AWS_REGION")
  # AuthString <- paste(SecretAccessKey, AccessKeyId, sep = ":")

  # Sys.setenv(
  #  AWS_ACCESS_KEY_ID = AccessKeyId,
  #  AWS_SECRET_ACCESS_KEY = SecretAccessKey,
  #  AWS_REGION = Region
  # )


  CognitoPaginateLoop <- TRUE
  CombinedUsers <- list()
  PaginationToken <- NULL
  counter <- 0
  maxcounter <- 7
  while (CognitoPaginateLoop) {
    counter <- counter + 1

    if (counter > maxcounter) {
      stop("Cognito pagination exceeded maxPages")
    }
    cognitoidentityprovider <- paws.security.identity::cognitoidentityprovider()
    list_users <- cognitoidentityprovider$list_users(
      UserPoolId = UserPoolId,
      # AttributesToGet,
      Limit = 60,
      PaginationToken = PaginationToken,
      Filter = Filter
    )
    userCount <- if (is.null(list_users$Users)) 0 else length(list_users$Users)
    PaginationToken <- list_users$PaginationToken
    CognitoPaginateLoop <- is.character(PaginationToken) &&
      length(PaginationToken) == 1 &&
      nchar(list_users$PaginationToken) > 0
    if (is.null(list_users$Users) || length(list_users$Users) == 0) {
      break
    }
    for (i in 1:length(list_users$Users)) {
      user <- list_users$Users[[i]]
      CombinedUser <- list(
        cognito = list(
          "Enabled" = user$Enabled,
          "UserCreateDate" = user$UserCreateDate,
          "UserLastModifiedDate" = user$UserLastModifiedDate,
          "UserStatus" = user$UserStatus,
          "Username" = user$Username,
          "email" = NULL,
          "email_verified" = NULL,
          "name" = NULL,
          "sub" = NULL,
          "gender" = NULL,
          "updated_at" = NULL,
          "custom:expirationDate" = NULL,
          "custom:expiration_date" = NULL,
          "custom:usergroup" = NULL,
          "custom:country" = NULL,
          "custom:cohort" = NULL,
          "custom:highest_degree" = NULL,
          "custom:profession" = NULL,
          "custom:type" = NULL,
          "custom:researchGroup" = NULL
        ),
        esp = list(
          "login" = NULL,
          "enabled" = NULL,
          "type" = NULL,
          "organization" = NULL,
          "email" = NULL,
          "researchGroup" = NULL,
          "cohort" = NULL,
          "highestDegree" = NULL,
          "profession" = NULL,
          "expirationDate" = NULL,
          "name" = NULL,
          "gender" = NULL,
          "country" = NULL,
          "usergroup" = NULL,
          "languageCode" = NULL
        )
      )
      for (j in 1:length(user$Attributes)) {
        attribute <- user$Attributes[[j]]
        CombinedUser$cognito[attribute$Name] <- attribute$Value
      }
      CombinedUsers[[CombinedUser$cognito$email]] <- CombinedUser
    }
  }

  emails <- names(CombinedUsers)
  emails <- lapply(emails, function(a) {
    paste0("'", a, "'", sep = "")
  })
  emails <- paste0(emails, collapse = ",", sep = "")
  params <- list(
    emails = emails
  )
  admins <- concerto.table.query(paste0(
    "SELECT * FROM EASI_admins WHERE login IN (",
    emails,
    ")"
  )) # TODO: Only fetch fields i use

  if (nrow(admins) > 0) {
    for (i in 1:nrow(admins)) {
      admin <- admins[i, ]
      email <- admin$login
      CombinedUsers[[email]]$esp <- list(
        "login" = admin$login,
        "enabled" = admin$enabled,
        "type" = admin$type,
        "organization" = admin$organization,
        "email" = admin$email,
        "researchGroup" = admin$researchGroup,
        "cohort" = admin$cohort,
        "highestDegree" = admin$highestDegree,
        "profession" = admin$profession,
        "expirationDate" = admin$expirationDate,
        "name" = admin$name,
        "gender" = admin$gender,
        "country" = admin$country,
        "usergroup" = admin$usergroup,
        "languageCode" = admin$languageCode
      )
    }
  }
  list(
    PaginationToken = NULL,
    CombinedUsers = CombinedUsers
  )
}

fetchDictionary <- function() {
  # TODO
}

logIn <- function(login, password, token) {
  admin <- getAdmin(login, password)
  if (admin$id < 0) {
    # error_state
    c.set("admin", NA, T) # log user out
    c.set("token", NA, T)
    return(list(user = NA, token = NA, expiryTime = NA, error = admin))
  }

  if (is.null(getElement(admin, "refreshToken"))) {
    newToken <- createLoginToken(admin, NULL)
  } else {
    token <- admin$refreshToken
    newToken <- createLoginToken(admin, token)
  }

  c.set("admin", admin, T)
  c.set("token", newToken$token, T)
  list(user = admin, token = newToken$token, expiryTime = newToken$expiryTime)
}

logInWithToken <- function(token) {
  adminResult <- getAdminFromToken(token)
  if (!is.null(adminResult$token)) {
    c.set("admin", adminResult$admin, T)
    c.set("token", token, T)
    list(user = adminResult$admin, token = token, expiryTime = adminResult$expiryTime)
  } else {
    list(user = NULL, token = NULL, expiryTime = NULL)
  }
}

setAdminLanguage <- function(languageCode) {
  admin <- c.get("admin", T)
  if (!is.list(admin)) {
    return(NULL)
  }

  concerto.table.query(
    "UPDATE EASI_admins SET languageCode='{{languageCode}}' WHERE id='{{id}}'",
    list(id = admin$id, languageCode = languageCode)
  )
}

getParticipantIdsForSelection <- function(selection, admin, exportExclusionFlag = FALSE) {
  # If you are using this to get participants for the export, make sure you exclude those with
  # the exportExclusion flag = true
  permissionSql <- getAdminPermissionSql(admin, "p")

  params <- list(
    admin_id = admin$id,
    admin_researchGroup = admin$researchGroup
  )

  exportExclusionSql <- ""

  if (exportExclusionFlag == TRUE) {
    exportExclusionSql <- " AND p.exportExclusion = 0 "
  }
  if (selection$mode == "explicit") {
    ids <- paste0(
      as.numeric(names(selection$includedIds)),
      collapse = ","
    )
    params$ids <- ids
    query <- paste0(
      "SELECT p.id ",
      "FROM EASI_participants p LEFT JOIN EASI_admins a ON a.id = p.admin_id",
      " WHERE",
      " p.id IN ({{ids}})",
      exportExclusionSql,
      permissionSql
    )

    rows <- concerto.table.query(query, params)
    return(rows[, "id"])
  } else {
    filterSql <- getFilterSql(list(filters = selection$filters))
    exclusionClauseSql <- getExcludedIdsSql(selection$excludedIds, "p")
    query <- paste0(
      "SELECT p.id ",
      "FROM EASI_participants p LEFT JOIN EASI_admins a ON a.id = p.admin_id",
      " WHERE ",
      filterSql,
      exclusionClauseSql,
      permissionSql,
      exportExclusionSql
    )
    rows <- concerto.table.query(query, params)
    return(rows[, "id"])
  }
  return(NULL)
}

createDownload <- function(selection, cols, session) {
  admin <- c.get("admin", T)
  if (!is.list(admin)) {
    return(list(
      success = FALSE,
      error = "Admin not found"
    ))
  }

  # Make the filepath:
  filename <- paste0(format(Sys.time(), "%Y%m%dT%H%M%SZ", tz = "GMT"), ".csv")
  testSession <- concerto.table.query(
    "SELECT hash FROM TestSession WHERE id='{{id}}'",
    list(id = concerto$session$id)
  )
  if (nrow(testSession) == 0) {
    return(list(
      success = FALSE,
      error = "Session not found"
    ))
  }

  dirPath <- paste0("/data/sessions/", testSession$hash, "/files")
  if (!dir.exists(dirPath)) {
    dir.create(dirPath, recursive = TRUE, showWarnings = FALSE)
  }

  filePath <- paste0(dirPath, "/", filename)
  # get the participant columns
  participantCols <- NULL
  validParticipantCols <- c(
    "id",
    "dateOfBirth",
    "countryOfResidence",
    "gender",
    "languageCode",
    "diagnoses",
    "diagnosesSelected",
    "initials",
    "email",
    "assessmentReason",
    "clinicalAssessmentReferrer",
    "researchProjectSelected",
    "researchGroup"
  )

  participantCols <- intersect(
    names(cols)[cols == "true"],
    validParticipantCols
  )

  # Get the participant Ids, exclude those with ExportExclusion true
  ids <- getParticipantIdsForSelection(selection, admin, TRUE)

  if (length(ids) == 0) {
    # No valid participant ids returned
    return(list(
      success = FALSE,
      error = "No valid participants found"
    ))
  }

  params <- list(
    ids = ids,
    admin_id = admin$id,
    admin_researchGroup = admin$researchGroup,
    participantCols = paste0(participantCols, collapse = ", ")
  )

  # Get the participants
  participantsSql <- paste0(
    "SELECT {{participantCols}} ",
    "FROM EASI_participants p ",
    "WHERE p.id IN ({{ids}})"
  )

  participants <- concerto.table.query(participantsSql, params)

  # get the testCodes
  testCodes <- concerto.table.query(
    "SELECT code FROM EASI_tests ORDER BY orderIndex ASC"
  )[, 1]
  filteredTestCodes <- NULL
  for (testCode in testCodes) {
    if (testCode %in% ls(cols) && cols[testCode] == "true") {
      filteredTestCodes <- c(filteredTestCodes, testCode)
    }
  }
  testCodes <- filteredTestCodes
  if (
    is.null(testCodes) &&
      (cols["testAdmin"] == "true" ||
        cols["testResponses"] == "true" ||
        cols["testScores"] == "true")
  ) {
    return(list(
      success = FALSE,
      error = "No test codes specified"
    ))
  }

  # Get the scores
  sessionSql <- getSessionSelectionSql(session, "se")
  scores <- data.frame()
  if (cols["testAdmin"] == "true" || cols["testScores"] == "true") {
    scoresSql <- paste0(
      "SELECT '",
      testCodes,
      "' COLLATE utf8_bin AS testCode,

  s.session_id,
  s.name COLLATE utf8_bin AS name,
  s.value COLLATE utf8_bin AS value,
  s.participant_id,
  a.id AS admin_id,
  a.login AS admin_login,
  se.dateAssessment AS dateAssessment,
  se.testIteration AS testIteration

  FROM ",
      testCodes,
      "_scores AS s

  LEFT JOIN ",
      testCodes,
      "_sessions AS se
    ON se.id = s.session_id

  LEFT JOIN EASI_admins AS a
    ON a.id = se.admin_id

  WHERE s.participant_id IN ({{ids}})",
      sessionSql
    )

    praxisSessionSql <- getSessionSelectionSql(session, "score")
    praxisSql <- paste0(
      "SELECT
      'PRAXIS' COLLATE utf8_bin AS testCode,
      NULL AS session_id,
      score.name COLLATE utf8_bin AS name,
      score.value AS value,
      score.participant_id,
      NULL AS admin_id,
      NULL AS admin_login,
      score.timeCreated AS dateAssessment,
      score.testIteration AS testIteration
   FROM PRAXIS_scores AS score
   WHERE score.participant_id IN ({{ids}})",
      praxisSessionSql
    )


    scoresSql <- paste0(
      "SELECT * FROM (",
      paste(c(scoresSql, praxisSql), collapse = " UNION ALL "),
      ") t ORDER BY testCode, name"
    )
    scores <- concerto.table.query(scoresSql, params)
    if (nrow(scores) == 0) {
      scores <- data.frame()
    }

    reactivitySessionSql <- getSessionSelectionSql(session, "score")
    reactivitySql <- paste0(
      "SELECT
      COALESCE(NULLIF(testCode, ''), 'Overall') AS testCode,
      score.trait,
      score.rating,
      score.participant_id,
      score.timeCreated AS dateAssessment,
      score.testIteration AS testIteration
      FROM reactivity_scores AS score
      WHERE score.participant_id IN ({{ids}})",
      reactivitySessionSql
    )

    ratings <- concerto.table.query(reactivitySql, params)
    if (nrow(ratings) == 0) {
      ratings <- data.frame()
    }
  }


  # now get responses
  responses <- data.frame()
  if (cols["testResponses"] == "true") {
    responsesSql <- paste0(
      "SELECT '",
      testCodes,
      "' COLLATE utf8_bin AS testCode,

  r.session_id,
  r.item_id,

  CASE
    WHEN r.value COLLATE utf8_bin = i.optionValue1 COLLATE utf8_bin
      THEN i.optionLabel1 COLLATE utf8_bin
    WHEN r.value COLLATE utf8_bin = i.optionValue2 COLLATE utf8_bin
      THEN i.optionLabel2 COLLATE utf8_bin
    WHEN r.value COLLATE utf8_bin = i.optionValue3 COLLATE utf8_bin
      THEN i.optionLabel3 COLLATE utf8_bin
    WHEN r.value COLLATE utf8_bin = i.optionValue4 COLLATE utf8_bin
      THEN i.optionLabel4 COLLATE utf8_bin
    WHEN r.value COLLATE utf8_bin = i.optionValue5 COLLATE utf8_bin
      THEN i.optionLabel5 COLLATE utf8_bin
  END label,

  r.score,
  r.value COLLATE utf8_bin AS value,
  r.skipped,
  r.skipReason COLLATE utf8_bin AS skipReason,
  r.scoreStatus COLLATE utf8_bin AS scoreStatus,
  se.participant_id,
  se.testIteration AS testIteration

  FROM ",
      testCodes,
      "_responses AS r

  LEFT JOIN ",
      testCodes,
      "_sessions AS se
    ON se.id = r.session_id

  LEFT JOIN ",
      testCodes,
      "_items AS i
    ON i.id = r.item_id

  WHERE se.participant_id IN ({{ids}})",
      sessionSql
    )
    responsesSql <- paste0(
      "SELECT * FROM (",
      paste0(responsesSql, collapse = " UNION ALL "),
      ") t ORDER BY testCode, item_id"
    )
    responses <- concerto.table.query(responsesSql, params)
  } else {
    responses <- data.frame()
  }


  # now do the R stuff
  dfi <- list()
  for (name in ls(participants)) {
    dfi[[name]] <- participants[[name]]
  }

  cellDefault <- NA
  colIndex <- length(dfi)
  adminColIndexOffset <- 0
  lastTestCode <- ""
  lastScoreName <- ""
  lastItemId <- 0

  # include the testScores
  if (
    (cols["testAdmin"] == "true" || cols["testScores"] == "true") &&
      nrow(scores) > 0
  ) {
    for (i in seq_len(nrow(scores))) {
      score <- scores[i, ]
      participantIndex <- which(participants$id == score$participant_id)

      if (score$testCode != lastTestCode) {
        if (cols["testAdmin"] == "true") {
          dfi[[paste0(score$testCode, ": admin_id")]] <- rep(
            cellDefault,
            nrow(participants)
          )
          dfi[[paste0(score$testCode, ": admin_login")]] <- rep(
            cellDefault,
            nrow(participants)
          )
          dfi[[paste0(score$testCode, ": dateAssessment")]] <- rep(
            cellDefault,
            nrow(participants)
          )

          colIndex <- colIndex + 3
          adminColIndexOffset <- 0
        }

        lastTestCode <- score$testCode
      }

      if (score$name != lastScoreName) {
        if (cols["testScores"] == "true") {
          dfi[[paste0(score$testCode, ": ", score$name)]] <- rep(
            cellDefault,
            nrow(participants)
          )

          colIndex <- colIndex + 1
          adminColIndexOffset <- adminColIndexOffset + 1
        }

        lastScoreName <- score$name
      }

      if (cols["testAdmin"] == "true") {
        dfi[[paste0(score$testCode, ": admin_id")]][[participantIndex]] <-
          score$admin_id

        dfi[[paste0(score$testCode, ": admin_login")]][[participantIndex]] <-
          score$admin_login

        dfi[[paste0(score$testCode, ": dateAssessment")]][[participantIndex]] <-
          score$dateAssessment
      }
      if (cols["testScores"] == "true") {
        dfi[[paste0(score$testCode, ": ", score$name)]][[participantIndex]] <-
          score$value
      }
    }
  }

  # Include the reactivity ratings
  if (nrow(ratings) > 0 && cols["testScores"] == "true") {
    for (i in seq_len(nrow(ratings))) {
      rating <- ratings[i, ]

      participantIndex <- which(
        participants$id == rating$participant_id
      )

      if (length(participantIndex) == 0) next

      columnName <- paste0(
        rating$testCode, ": ", rating$trait
      )

      # Create column if it doesn't exist
      if (!columnName %in% names(dfi)) {
        dfi[[columnName]] <- rep(
          cellDefault,
          nrow(participants)
        )

        colIndex <- colIndex + 1
      }

      # Populate participant's rating
      dfi[[columnName]][participantIndex] <- rating$rating
    }
  }

  # include test responses
  if ((cols["testResponses"] == "true") && (nrow(responses) > 0)) {
    for (i in 1:nrow(responses)) {
      response <- responses[i, ]
      participantIndex <- which(participants$id == response$participant_id)

      if (response$testCode != lastTestCode || response$item_id != lastItemId) {
        dfi[[paste0(
          response$testCode,
          ": item #",
          response$item_id,
          " response label"
        )]] <- rep(cellDefault, nrow(participants))
        dfi[[paste0(
          response$testCode,
          ": item #",
          response$item_id,
          " response value"
        )]] <- rep(cellDefault, nrow(participants))

        dfi[[paste0(
          response$testCode,
          ": item #",
          response$item_id,
          " response score"
        )]] <- rep(cellDefault, nrow(participants))
        dfi[[paste0(
          response$testCode,
          ": item #",
          response$item_id,
          " response score status"
        )]] <- rep(cellDefault, nrow(participants))
        dfi[[paste0(
          response$testCode,
          ": item #",
          response$item_id,
          " response skipped"
        )]] <- rep(cellDefault, nrow(participants))
        dfi[[paste0(
          response$testCode,
          ": item #",
          response$item_id,
          " response skip reason"
        )]] <- rep(cellDefault, nrow(participants))

        colIndex <- colIndex + 6
        lastTestCode <- response$testCode
        lastItemId <- response$item_id
      }

      dfi[[colIndex - 5]][[participantIndex]] <- response$label
      dfi[[colIndex - 4]][[participantIndex]] <- response$value
      dfi[[colIndex - 3]][[participantIndex]] <- response$score
      dfi[[colIndex - 2]][[participantIndex]] <- response$scoreStatus
      dfi[[colIndex - 1]][[participantIndex]] <- response$skipped
      dfi[[colIndex]][[participantIndex]] <- response$skipReason
    }
  }

  result <- data.frame(dfi, check.rows = F, check.names = F, fix.empty.names = F)

  write.csv(result, filePath, row.names = F, na = "")
  return(list(
    success = TRUE,
    filename = filename,
    url = filePath
  ))
}

list(
  logIn = function(response) {
    logIn(response$login, response$password, response$token)
  },
  logInWithToken = function(response) {
    logInWithToken(response$token)
  },
  logInWithCode = function(response) {
    logIn("Code", response$code, response$token) # TODO: Potentially unsafe
  },
  logOut = function(response) {
    c.set("admin", NA, T)
    c.set("token", NA, T)
  },
  fetchAdmins = function(response) {
    fetchAdmins(response)
  },
  fetchParticipants = function(response) {
    query <- response$query
    filters <- response$filters

    if (is.character(filters)) {
      filters <- jsonlite::fromJSON(filters, simplifyVector = FALSE)
    }
    fetchParticipantsInternal(query, filters)
  },
  fetchSingleParticipant = function(response) {
    list(participant = fetchSingleParticipant(response$id))
  },
  deleteParticipants = function(response) {
    deleteParticipantsTransactions(response$selection)
  },
  toggleArchivedParticipants = function(response) {
    toggleArchivedParticipants(response$selection)
  },
  createDownload = function(response) {
    createDownload(response$selection, response$cols, response$session)
  },
  addParticipant = function(response) {
    result <- addParticipant(response$participant)
    list(participant = result)
  },
  createParticipant = function(response) {
    result <- createParticipant(response$participant)
    list(participant = result)
  },
  saveParticipant = function(response) {
    result <- saveParticipant(response$participant)
    list(participant = result)
  },
  fetchAllTests = function(response) {
    result <- fetchAllTests()
    list(tests = result)
  },
  fetchSessionMaxIteration = function(response) {
    result <- fetchSessionMaxIteration(response$participant_id)
  },
  fetchSessions = function(response) {
    fetchSessions(response)
  },
  processSessionRows = function(response) {
    result <- processSessionRows(response$session)
  },
  addSession = function(response) {
    result <- addSession(response$session)
    list(session = result)
  },
  deleteSessions = function(response) {
    deleteSessions(response$ids)
  },
  fetchScores = function(response) {
    result <- fetchScores(response)
  },
  fetchTestSessions = function(response) {
    result <- fetchTestSessions(response)
  },
  fetchSessionScores = function(response) {
    result <- fetchSessionScores(response$testCode, response$sessionId)
  },
  fetchSessionResponses = function(response) {
    result <- fetchSessionResponses(response$testCode, response$sessionId)
  },
  fetchDemographics = function(response) {
    result <- fetchDemographics(response$participantId)
    list(demographics = result)
  },
  emailSession = function(response) {
    sendSessionEmail(response$session)
  },
  importParticipant = function(response) {
    importParticipant(response)
  },
  sendParentEmail = function(response) {
    sendParentEmail(response$participant)
  },
  updateUserProfile = function(response) {
    profileOutput <- updateUserProfile(response$user, response$token)

    if (is.null(profileOutput$token)) {
      # error_state
      c.set("admin", NA, T) # log user out
      c.set("token", NA, T)
      return(list(user = NA, token = NA, error = profileOutput))
    }
    list(
      user = profileOutput$user,
      token = response$token,
      error = profileOutput$error
    )
  },
  refreshUserProfile = function(response) {
    profileOutput <- refreshUserProfile(response$user, response$token)

    if (is.null(profileOutput$token)) {
      # error_state
      c.set("admin", NA, T) # log user out
      c.set("token", NA, T)
      return(list(user = NA, token = NA, error = profileOutput))
    }
    list(
      user = profileOutput$user,
      token = response$token,
      error = profileOutput$error
    )
  },
  fetchDictionary = function(response) {
    fetchDictionary()
  },
  setAdminLanguage = function(response) {
    setAdminLanguage(response$languageCode)
  }
)
