## R CMD check results

0 errors | 0 warnings | 1 note

* This is a new release.

## Notes for CRAN

* Functions that query web services are wrapped in \donttest{} with a check
  that the service can be reached, and the tests that use them are mocked so
  that no test needs a network connection.
