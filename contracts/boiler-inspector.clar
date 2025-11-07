;; Industrial Boiler Inspection Contract
;; Schedule safety inspections, verify operator certifications, track maintenance history, document violations, and ensure compliance

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-boiler-not-found (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-input (err u104))
(define-constant err-inspection-not-found (err u105))
(define-constant err-certification-not-found (err u106))
(define-constant err-maintenance-not-found (err u107))
(define-constant err-violation-not-found (err u108))

;; Data Variables
(define-data-var boiler-id-nonce uint u0)
(define-data-var inspection-id-nonce uint u0)
(define-data-var certification-id-nonce uint u0)
(define-data-var maintenance-id-nonce uint u0)
(define-data-var violation-id-nonce uint u0)

;; Data Maps

;; Boiler Registration
(define-map boilers
    { boiler-id: uint }
    {
        facility-name: (string-ascii 100),
        manufacturer: (string-ascii 100),
        serial-number: (string-ascii 50),
        installation-date: uint,
        max-pressure: uint,
        max-temperature: uint,
        capacity: uint,
        facility-manager: principal,
        operational-status: (string-ascii 20),
        last-inspection: uint,
        next-inspection-due: uint,
        registered-at: uint
    }
)

;; Inspection Records
(define-map inspections
    { inspection-id: uint }
    {
        boiler-id: uint,
        inspector: principal,
        inspection-type: (string-ascii 30),
        inspection-date: uint,
        passed: bool,
        findings: (string-ascii 500),
        pressure-test-result: uint,
        safety-valve-tested: bool,
        next-inspection-date: uint,
        certification-issued: bool
    }
)

;; Operator Certifications
(define-map operator-certifications
    { certification-id: uint }
    {
        operator: principal,
        certification-type: (string-ascii 50),
        certification-number: (string-ascii 50),
        issue-date: uint,
        expiration-date: uint,
        issuing-authority: (string-ascii 100),
        is-valid: bool,
        boiler-class: (string-ascii 20)
    }
)

;; Maintenance Records
(define-map maintenance-records
    { maintenance-id: uint }
    {
        boiler-id: uint,
        maintenance-type: (string-ascii 50),
        performed-by: principal,
        service-date: uint,
        description: (string-ascii 500),
        parts-replaced: (string-ascii 300),
        cost: uint,
        next-service-due: uint
    }
)

;; Violation Records
(define-map violations
    { violation-id: uint }
    {
        boiler-id: uint,
        violation-type: (string-ascii 100),
        severity: uint,
        discovered-date: uint,
        discovered-by: principal,
        description: (string-ascii 500),
        corrective-action-required: (string-ascii 500),
        resolved: bool,
        resolution-date: (optional uint),
        verified-by: (optional principal)
    }
)

;; Authorization Maps
(define-map inspectors principal bool)
(define-map facility-managers principal uint)
(define-map certified-operators principal bool)

;; Read-only functions

(define-read-only (get-boiler (boiler-id uint))
    (map-get? boilers { boiler-id: boiler-id })
)

(define-read-only (get-inspection (inspection-id uint))
    (map-get? inspections { inspection-id: inspection-id })
)

(define-read-only (get-operator-certification (certification-id uint))
    (map-get? operator-certifications { certification-id: certification-id })
)

(define-read-only (get-maintenance-record (maintenance-id uint))
    (map-get? maintenance-records { maintenance-id: maintenance-id })
)

(define-read-only (get-violation (violation-id uint))
    (map-get? violations { violation-id: violation-id })
)

(define-read-only (is-inspector (address principal))
    (default-to false (map-get? inspectors address))
)

(define-read-only (is-certified-operator (address principal))
    (default-to false (map-get? certified-operators address))
)

(define-read-only (get-facility-for-manager (manager principal))
    (map-get? facility-managers manager)
)

(define-read-only (get-boiler-id-nonce)
    (var-get boiler-id-nonce)
)

(define-read-only (get-inspection-id-nonce)
    (var-get inspection-id-nonce)
)

(define-read-only (get-certification-id-nonce)
    (var-get certification-id-nonce)
)

(define-read-only (get-maintenance-id-nonce)
    (var-get maintenance-id-nonce)
)

(define-read-only (get-violation-id-nonce)
    (var-get violation-id-nonce)
)

;; Authorization functions

(define-public (add-inspector (inspector principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (map-set inspectors inspector true))
    )
)

(define-public (remove-inspector (inspector principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (map-delete inspectors inspector))
    )
)

;; Boiler Management

(define-public (register-boiler
    (facility-name (string-ascii 100))
    (manufacturer (string-ascii 100))
    (serial-number (string-ascii 50))
    (installation-date uint)
    (max-pressure uint)
    (max-temperature uint)
    (capacity uint)
    (facility-manager principal)
    (next-inspection-due uint))
    (let
        (
            (new-boiler-id (+ (var-get boiler-id-nonce) u1))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (> capacity u0) err-invalid-input)
        (asserts! (> max-pressure u0) err-invalid-input)
        (map-set boilers
            { boiler-id: new-boiler-id }
            {
                facility-name: facility-name,
                manufacturer: manufacturer,
                serial-number: serial-number,
                installation-date: installation-date,
                max-pressure: max-pressure,
                max-temperature: max-temperature,
                capacity: capacity,
                facility-manager: facility-manager,
                operational-status: "active",
                last-inspection: u0,
                next-inspection-due: next-inspection-due,
                registered-at: stacks-block-height
            }
        )
        (map-set facility-managers facility-manager new-boiler-id)
        (var-set boiler-id-nonce new-boiler-id)
        (ok new-boiler-id)
    )
)

(define-public (update-operational-status (boiler-id uint) (new-status (string-ascii 20)))
    (let
        (
            (boiler (unwrap! (get-boiler boiler-id) err-boiler-not-found))
            (manager-boiler-id (unwrap! (get-facility-for-manager tx-sender) err-not-authorized))
        )
        (asserts! (is-eq manager-boiler-id boiler-id) err-not-authorized)
        (map-set boilers
            { boiler-id: boiler-id }
            (merge boiler { operational-status: new-status })
        )
        (ok true)
    )
)

;; Inspection Management

(define-public (schedule-inspection
    (boiler-id uint)
    (inspection-type (string-ascii 30))
    (findings (string-ascii 500))
    (pressure-test-result uint)
    (safety-valve-tested bool)
    (passed bool)
    (next-inspection-date uint)
    (certification-issued bool))
    (let
        (
            (new-inspection-id (+ (var-get inspection-id-nonce) u1))
            (boiler (unwrap! (get-boiler boiler-id) err-boiler-not-found))
        )
        (asserts! (is-inspector tx-sender) err-not-authorized)
        (map-set inspections
            { inspection-id: new-inspection-id }
            {
                boiler-id: boiler-id,
                inspector: tx-sender,
                inspection-type: inspection-type,
                inspection-date: stacks-block-height,
                passed: passed,
                findings: findings,
                pressure-test-result: pressure-test-result,
                safety-valve-tested: safety-valve-tested,
                next-inspection-date: next-inspection-date,
                certification-issued: certification-issued
            }
        )
        (map-set boilers
            { boiler-id: boiler-id }
            (merge boiler {
                last-inspection: stacks-block-height,
                next-inspection-due: next-inspection-date
            })
        )
        (var-set inspection-id-nonce new-inspection-id)
        (ok new-inspection-id)
    )
)

;; Operator Certification Management

(define-public (register-certification
    (operator principal)
    (certification-type (string-ascii 50))
    (certification-number (string-ascii 50))
    (issue-date uint)
    (expiration-date uint)
    (issuing-authority (string-ascii 100))
    (boiler-class (string-ascii 20)))
    (let
        (
            (new-certification-id (+ (var-get certification-id-nonce) u1))
        )
        (asserts! (or (is-eq tx-sender contract-owner) (is-inspector tx-sender)) err-not-authorized)
        (asserts! (> expiration-date issue-date) err-invalid-input)
        (map-set operator-certifications
            { certification-id: new-certification-id }
            {
                operator: operator,
                certification-type: certification-type,
                certification-number: certification-number,
                issue-date: issue-date,
                expiration-date: expiration-date,
                issuing-authority: issuing-authority,
                is-valid: true,
                boiler-class: boiler-class
            }
        )
        (map-set certified-operators operator true)
        (var-set certification-id-nonce new-certification-id)
        (ok new-certification-id)
    )
)

(define-public (revoke-certification (certification-id uint))
    (let
        (
            (certification (unwrap! (get-operator-certification certification-id) err-certification-not-found))
        )
        (asserts! (or (is-eq tx-sender contract-owner) (is-inspector tx-sender)) err-not-authorized)
        (map-set operator-certifications
            { certification-id: certification-id }
            (merge certification { is-valid: false })
        )
        (map-delete certified-operators (get operator certification))
        (ok true)
    )
)

;; Maintenance Management

(define-public (record-maintenance
    (boiler-id uint)
    (maintenance-type (string-ascii 50))
    (description (string-ascii 500))
    (parts-replaced (string-ascii 300))
    (cost uint)
    (next-service-due uint))
    (let
        (
            (new-maintenance-id (+ (var-get maintenance-id-nonce) u1))
            (boiler (unwrap! (get-boiler boiler-id) err-boiler-not-found))
            (manager-boiler-id (unwrap! (get-facility-for-manager tx-sender) err-not-authorized))
        )
        (asserts! (is-eq manager-boiler-id boiler-id) err-not-authorized)
        (map-set maintenance-records
            { maintenance-id: new-maintenance-id }
            {
                boiler-id: boiler-id,
                maintenance-type: maintenance-type,
                performed-by: tx-sender,
                service-date: stacks-block-height,
                description: description,
                parts-replaced: parts-replaced,
                cost: cost,
                next-service-due: next-service-due
            }
        )
        (var-set maintenance-id-nonce new-maintenance-id)
        (ok new-maintenance-id)
    )
)

;; Violation Management

(define-public (document-violation
    (boiler-id uint)
    (violation-type (string-ascii 100))
    (severity uint)
    (description (string-ascii 500))
    (corrective-action-required (string-ascii 500)))
    (let
        (
            (new-violation-id (+ (var-get violation-id-nonce) u1))
        )
        (asserts! (is-inspector tx-sender) err-not-authorized)
        (asserts! (is-some (get-boiler boiler-id)) err-boiler-not-found)
        (asserts! (<= severity u5) err-invalid-input)
        (asserts! (> severity u0) err-invalid-input)
        (map-set violations
            { violation-id: new-violation-id }
            {
                boiler-id: boiler-id,
                violation-type: violation-type,
                severity: severity,
                discovered-date: stacks-block-height,
                discovered-by: tx-sender,
                description: description,
                corrective-action-required: corrective-action-required,
                resolved: false,
                resolution-date: none,
                verified-by: none
            }
        )
        (var-set violation-id-nonce new-violation-id)
        (ok new-violation-id)
    )
)

(define-public (resolve-violation (violation-id uint))
    (let
        (
            (violation (unwrap! (get-violation violation-id) err-violation-not-found))
        )
        (asserts! (is-inspector tx-sender) err-not-authorized)
        (map-set violations
            { violation-id: violation-id }
            (merge violation {
                resolved: true,
                resolution-date: (some stacks-block-height),
                verified-by: (some tx-sender)
            })
        )
        (ok true)
    )
)

;; Compliance Check Functions

(define-public (mark-inspection-overdue (boiler-id uint))
    (let
        (
            (boiler (unwrap! (get-boiler boiler-id) err-boiler-not-found))
        )
        (asserts! (is-inspector tx-sender) err-not-authorized)
        (asserts! (>= stacks-block-height (get next-inspection-due boiler)) err-invalid-input)
        (map-set boilers
            { boiler-id: boiler-id }
            (merge boiler { operational-status: "inspection-overdue" })
        )
        (ok true)
    )
)

