;;; tests/test-niori-fhir-timeout.el --- K7 regression -*-
;;; lexical-binding: t; -*-
(require 'ert)
(require 'niori-fhir)
(ert-deftest niori-fhir-fetch-errors-cleanly-without-server ()
  "Without a configured server the fetch is a clear user error."
  (let ((niori-fhir-server-url nil))
    (should-error (niori-fhir-fetch "/Patient") :type 'user-error)))
(ert-deftest niori-fhir-fetch-bounded-on-refused-connection ()
  "A refused connection returns promptly as an error, not a hang."
  (let ((niori-fhir-server-url "http://127.0.0.1:9")
        (niori-fhir-timeout 3))
    (should-error (niori-fhir-fetch "/Patient"))))
