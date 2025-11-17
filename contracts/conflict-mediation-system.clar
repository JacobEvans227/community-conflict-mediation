;; Conflict Mediation System Contract
;; Manages mediator training, case management, restorative justice, and peace-building

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-input (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-not-certified (err u105))
(define-constant err-case-closed (err u106))

;; Data Variables
(define-data-var total-mediators uint u0)
(define-data-var total-cases uint u0)
(define-data-var total-resolved-cases uint u0)
(define-data-var next-session-id uint u1)
(define-data-var next-agreement-id uint u1)
(define-data-var next-workshop-id uint u1)

;; Data Maps

;; Mediator Profiles
(define-map mediator-profiles
  { mediator-id: uint }
  {
    mediator: principal,
    specialization: (string-ascii 100),
    registration-block: uint,
    certified: bool,
    certification-expiry: uint,
    cases-completed: uint,
    success-rate: uint
  }
)

;; Mediator Training
(define-map mediator-training
  { mediator-id: uint, training-id: uint }
  {
    training-name: (string-ascii 100),
    completion-block: uint,
    hours: uint,
    trainer: principal
  }
)

;; Conflict Cases
(define-map conflict-cases
  { case-id: uint }
  {
    requester: principal,
    case-type: (string-ascii 50),
    intake-block: uint,
    assigned-mediator: uint,
    status: (string-ascii 20),
    parties-count: uint,
    priority: uint
  }
)

;; Case Parties
(define-map case-parties
  { case-id: uint, party-id: uint }
  {
    party: principal,
    role: (string-ascii 30),
    consent-given: bool,
    participation-status: (string-ascii 20)
  }
)

;; Mediation Sessions
(define-map mediation-sessions
  { session-id: uint }
  {
    case-id: uint,
    mediator-id: uint,
    session-block: uint,
    duration: uint,
    session-type: (string-ascii 50),
    outcome-notes: (string-ascii 300)
  }
)

;; Resolution Agreements
(define-map resolution-agreements
  { agreement-id: uint }
  {
    case-id: uint,
    agreement-block: uint,
    terms: (string-ascii 500),
    compliance-deadline: uint,
    all-parties-signed: bool
  }
)

;; Agreement Compliance
(define-map agreement-compliance
  { agreement-id: uint, check-id: uint }
  {
    check-block: uint,
    compliant: bool,
    notes: (string-ascii 200),
    verifier: principal
  }
)

;; Peace-Building Workshops
(define-map workshops
  { workshop-id: uint }
  {
    title: (string-ascii 100),
    facilitator: principal,
    scheduled-block: uint,
    capacity: uint,
    enrolled: uint,
    topic: (string-ascii 100)
  }
)

;; Workshop Participation
(define-map workshop-participation
  { workshop-id: uint, participant: principal }
  {
    enrollment-block: uint,
    attended: bool,
    certificate-issued: bool
  }
)

;; Restorative Justice Processes
(define-map restorative-processes
  { case-id: uint, process-id: uint }
  {
    process-type: (string-ascii 50),
    start-block: uint,
    participants-count: uint,
    accountability-plan: (string-ascii 300),
    completion-status: (string-ascii 20)
  }
)

;; Read-only functions

(define-read-only (get-mediator-profile (mediator-id uint))
  (map-get? mediator-profiles { mediator-id: mediator-id })
)

(define-read-only (get-conflict-case (case-id uint))
  (map-get? conflict-cases { case-id: case-id })
)

(define-read-only (get-mediation-session (session-id uint))
  (map-get? mediation-sessions { session-id: session-id })
)

(define-read-only (get-resolution-agreement (agreement-id uint))
  (map-get? resolution-agreements { agreement-id: agreement-id })
)

(define-read-only (get-workshop (workshop-id uint))
  (map-get? workshops { workshop-id: workshop-id })
)

(define-read-only (get-case-party (case-id uint) (party-id uint))
  (map-get? case-parties { case-id: case-id, party-id: party-id })
)

(define-read-only (get-total-mediators)
  (ok (var-get total-mediators))
)

(define-read-only (get-total-cases)
  (ok (var-get total-cases))
)

(define-read-only (get-total-resolved-cases)
  (ok (var-get total-resolved-cases))
)

;; Public functions

;; Register Mediator
(define-public (register-mediator (specialization (string-ascii 100)))
  (let
    (
      (mediator-id (+ (var-get total-mediators) u1))
    )
    (asserts! (> (len specialization) u0) err-invalid-input)
    
    (map-set mediator-profiles
      { mediator-id: mediator-id }
      {
        mediator: tx-sender,
        specialization: specialization,
        registration-block: stacks-block-height,
        certified: false,
        certification-expiry: u0,
        cases-completed: u0,
        success-rate: u0
      }
    )
    (var-set total-mediators mediator-id)
    (ok mediator-id)
  )
)

;; Certify Mediator
(define-public (certify-mediator (mediator-id uint) (expiry-block uint))
  (let
    (
      (mediator (unwrap! (get-mediator-profile mediator-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> expiry-block stacks-block-height) err-invalid-input)
    
    (map-set mediator-profiles
      { mediator-id: mediator-id }
      (merge mediator { certified: true, certification-expiry: expiry-block })
    )
    (ok true)
  )
)

;; Record Training
(define-public (record-training
  (mediator-id uint)
  (training-id uint)
  (training-name (string-ascii 100))
  (hours uint))
  (begin
    (asserts! (is-some (get-mediator-profile mediator-id)) err-not-found)
    (asserts! (> hours u0) err-invalid-input)
    
    (map-set mediator-training
      { mediator-id: mediator-id, training-id: training-id }
      {
        training-name: training-name,
        completion-block: stacks-block-height,
        hours: hours,
        trainer: tx-sender
      }
    )
    (ok true)
  )
)

;; Register Conflict Case
(define-public (register-conflict-case
  (case-type (string-ascii 50))
  (parties-count uint)
  (priority uint))
  (let
    (
      (case-id (+ (var-get total-cases) u1))
    )
    (asserts! (> parties-count u1) err-invalid-input)
    (asserts! (<= priority u5) err-invalid-input)
    
    (map-set conflict-cases
      { case-id: case-id }
      {
        requester: tx-sender,
        case-type: case-type,
        intake-block: stacks-block-height,
        assigned-mediator: u0,
        status: "pending",
        parties-count: parties-count,
        priority: priority
      }
    )
    (var-set total-cases case-id)
    (ok case-id)
  )
)

;; Assign Mediator to Case
(define-public (assign-mediator-to-case (case-id uint) (mediator-id uint))
  (let
    (
      (case-data (unwrap! (get-conflict-case case-id) err-not-found))
      (mediator (unwrap! (get-mediator-profile mediator-id) err-not-found))
    )
    (asserts! (get certified mediator) err-not-certified)
    (asserts! (is-eq (get status case-data) "pending") err-invalid-input)
    
    (map-set conflict-cases
      { case-id: case-id }
      (merge case-data { assigned-mediator: mediator-id, status: "assigned" })
    )
    (ok true)
  )
)

;; Add Case Party
(define-public (add-case-party
  (case-id uint)
  (party-id uint)
  (party principal)
  (role (string-ascii 30)))
  (begin
    (asserts! (is-some (get-conflict-case case-id)) err-not-found)
    
    (map-set case-parties
      { case-id: case-id, party-id: party-id }
      {
        party: party,
        role: role,
        consent-given: false,
        participation-status: "invited"
      }
    )
    (ok true)
  )
)

;; Party Give Consent
(define-public (give-consent (case-id uint) (party-id uint))
  (let
    (
      (party-data (unwrap! (get-case-party case-id party-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get party party-data)) err-unauthorized)
    
    (map-set case-parties
      { case-id: case-id, party-id: party-id }
      (merge party-data { consent-given: true, participation-status: "consented" })
    )
    (ok true)
  )
)

;; Log Mediation Session
(define-public (log-mediation-session
  (case-id uint)
  (mediator-id uint)
  (duration uint)
  (session-type (string-ascii 50))
  (outcome-notes (string-ascii 300)))
  (let
    (
      (session-id (var-get next-session-id))
      (case-data (unwrap! (get-conflict-case case-id) err-not-found))
    )
    (asserts! (is-eq (get assigned-mediator case-data) mediator-id) err-unauthorized)
    (asserts! (> duration u0) err-invalid-input)
    
    (map-set mediation-sessions
      { session-id: session-id }
      {
        case-id: case-id,
        mediator-id: mediator-id,
        session-block: stacks-block-height,
        duration: duration,
        session-type: session-type,
        outcome-notes: outcome-notes
      }
    )
    (var-set next-session-id (+ session-id u1))
    (ok session-id)
  )
)

;; Create Resolution Agreement
(define-public (create-resolution-agreement
  (case-id uint)
  (terms (string-ascii 500))
  (compliance-deadline uint))
  (let
    (
      (agreement-id (var-get next-agreement-id))
      (case-data (unwrap! (get-conflict-case case-id) err-not-found))
    )
    (asserts! (> compliance-deadline stacks-block-height) err-invalid-input)
    (asserts! (not (is-eq (get status case-data) "closed")) err-case-closed)
    
    (map-set resolution-agreements
      { agreement-id: agreement-id }
      {
        case-id: case-id,
        agreement-block: stacks-block-height,
        terms: terms,
        compliance-deadline: compliance-deadline,
        all-parties-signed: false
      }
    )
    (var-set next-agreement-id (+ agreement-id u1))
    (ok agreement-id)
  )
)

;; Sign Agreement
(define-public (sign-agreement (agreement-id uint))
  (let
    (
      (agreement (unwrap! (get-resolution-agreement agreement-id) err-not-found))
    )
    (map-set resolution-agreements
      { agreement-id: agreement-id }
      (merge agreement { all-parties-signed: true })
    )
    (ok true)
  )
)

;; Check Agreement Compliance
(define-public (check-agreement-compliance
  (agreement-id uint)
  (check-id uint)
  (compliant bool)
  (notes (string-ascii 200)))
  (begin
    (asserts! (is-some (get-resolution-agreement agreement-id)) err-not-found)
    
    (map-set agreement-compliance
      { agreement-id: agreement-id, check-id: check-id }
      {
        check-block: stacks-block-height,
        compliant: compliant,
        notes: notes,
        verifier: tx-sender
      }
    )
    (ok true)
  )
)

;; Close Case
(define-public (close-case (case-id uint))
  (let
    (
      (case-data (unwrap! (get-conflict-case case-id) err-not-found))
      (mediator (unwrap! (get-mediator-profile (get assigned-mediator case-data)) err-not-found))
    )
    (map-set conflict-cases
      { case-id: case-id }
      (merge case-data { status: "closed" })
    )
    
    (map-set mediator-profiles
      { mediator-id: (get assigned-mediator case-data) }
      (merge mediator { cases-completed: (+ (get cases-completed mediator) u1) })
    )
    
    (var-set total-resolved-cases (+ (var-get total-resolved-cases) u1))
    (ok true)
  )
)

;; Create Workshop
(define-public (create-workshop
  (title (string-ascii 100))
  (scheduled-block uint)
  (capacity uint)
  (topic (string-ascii 100)))
  (let
    (
      (workshop-id (var-get next-workshop-id))
    )
    (asserts! (> capacity u0) err-invalid-input)
    (asserts! (> scheduled-block stacks-block-height) err-invalid-input)
    
    (map-set workshops
      { workshop-id: workshop-id }
      {
        title: title,
        facilitator: tx-sender,
        scheduled-block: scheduled-block,
        capacity: capacity,
        enrolled: u0,
        topic: topic
      }
    )
    (var-set next-workshop-id (+ workshop-id u1))
    (ok workshop-id)
  )
)

;; Enroll in Workshop
(define-public (enroll-in-workshop (workshop-id uint))
  (let
    (
      (workshop (unwrap! (get-workshop workshop-id) err-not-found))
    )
    (asserts! (< (get enrolled workshop) (get capacity workshop)) err-invalid-input)
    (asserts! (is-none (map-get? workshop-participation { workshop-id: workshop-id, participant: tx-sender })) err-already-exists)
    
    (map-set workshop-participation
      { workshop-id: workshop-id, participant: tx-sender }
      {
        enrollment-block: stacks-block-height,
        attended: false,
        certificate-issued: false
      }
    )
    
    (map-set workshops
      { workshop-id: workshop-id }
      (merge workshop { enrolled: (+ (get enrolled workshop) u1) })
    )
    (ok true)
  )
)

;; Record Workshop Attendance
(define-public (record-attendance (workshop-id uint) (participant principal))
  (let
    (
      (workshop (unwrap! (get-workshop workshop-id) err-not-found))
      (participation (unwrap! (map-get? workshop-participation { workshop-id: workshop-id, participant: participant }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get facilitator workshop)) err-unauthorized)
    
    (map-set workshop-participation
      { workshop-id: workshop-id, participant: participant }
      (merge participation { attended: true, certificate-issued: true })
    )
    (ok true)
  )
)

;; Create Restorative Process
(define-public (create-restorative-process
  (case-id uint)
  (process-id uint)
  (process-type (string-ascii 50))
  (participants-count uint)
  (accountability-plan (string-ascii 300)))
  (begin
    (asserts! (is-some (get-conflict-case case-id)) err-not-found)
    (asserts! (> participants-count u0) err-invalid-input)
    
    (map-set restorative-processes
      { case-id: case-id, process-id: process-id }
      {
        process-type: process-type,
        start-block: stacks-block-height,
        participants-count: participants-count,
        accountability-plan: accountability-plan,
        completion-status: "in-progress"
      }
    )
    (ok true)
  )
)

;; Update Case Status
(define-public (update-case-status (case-id uint) (new-status (string-ascii 20)))
  (let
    (
      (case-data (unwrap! (get-conflict-case case-id) err-not-found))
    )
    (map-set conflict-cases
      { case-id: case-id }
      (merge case-data { status: new-status })
    )
    (ok true)
  )
)

