;; Packaging Platform for Food Packaging Services
;; Handles design development, material selection, production coordination, and quality assurance

(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-status (err u103))

(define-data-var project-nonce uint u0)

(define-map packaging-projects
  { project-id: uint }
  {
    client: principal,
    designer: principal,
    design-hash: (string-ascii 64),
    material-type: (string-ascii 50),
    status: (string-ascii 20),
    design-approved: bool,
    production-started: bool,
    quality-certified: bool,
    created-at: uint
  }
)

(define-map material-specifications
  { project-id: uint }
  {
    material-name: (string-ascii 50),
    supplier: (string-ascii 100),
    sustainability-rating: uint,
    specifications-hash: (string-ascii 64),
    approved-by: (optional principal)
  }
)

(define-map quality-checks
  { project-id: uint, check-sequence: uint }
  {
    inspector: principal,
    check-type: (string-ascii 30),
    result: bool,
    notes-hash: (string-ascii 64),
    timestamp: uint
  }
)

(define-map designers
  { designer: principal }
  { verified: bool, projects-completed: uint, rating: uint }
)

(define-public (register-designer)
  (ok (map-set designers
    { designer: tx-sender }
    { verified: false, projects-completed: u0, rating: u0 }
  ))
)

(define-public (verify-designer (designer principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (let
      (
        (designer-data (unwrap! (map-get? designers { designer: designer }) err-not-found))
      )
      (ok (map-set designers
        { designer: designer }
        (merge designer-data { verified: true })
      ))
    )
  )
)

(define-public (create-project
  (design-hash (string-ascii 64))
  (material-type (string-ascii 50)))
  (let
    (
      (project-id (var-get project-nonce))
    )
    (map-set packaging-projects
      { project-id: project-id }
      {
        client: tx-sender,
        designer: tx-sender,
        design-hash: design-hash,
        material-type: material-type,
        status: "design",
        design-approved: false,
        production-started: false,
        quality-certified: false,
        created-at: stacks-block-height
      }
    )
    (var-set project-nonce (+ project-id u1))
    (ok project-id)
  )
)

(define-public (assign-designer (project-id uint) (designer principal))
  (let
    (
      (project (unwrap! (map-get? packaging-projects { project-id: project-id }) err-not-found))
      (designer-data (unwrap! (map-get? designers { designer: designer }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get client project)) err-unauthorized)
    (asserts! (get verified designer-data) err-unauthorized)
    (ok (map-set packaging-projects
      { project-id: project-id }
      (merge project { designer: designer })
    ))
  )
)

(define-public (set-material-spec
  (project-id uint)
  (material-name (string-ascii 50))
  (supplier (string-ascii 100))
  (sustainability-rating uint)
  (specifications-hash (string-ascii 64)))
  (let
    (
      (project (unwrap! (map-get? packaging-projects { project-id: project-id }) err-not-found))
    )
    (asserts! (or (is-eq tx-sender (get designer project)) (is-eq tx-sender (get client project))) err-unauthorized)
    (asserts! (<= sustainability-rating u100) err-invalid-status)
    (ok (map-set material-specifications
      { project-id: project-id }
      {
        material-name: material-name,
        supplier: supplier,
        sustainability-rating: sustainability-rating,
        specifications-hash: specifications-hash,
        approved-by: none
      }
    ))
  )
)

(define-public (approve-design (project-id uint))
  (let
    (
      (project (unwrap! (map-get? packaging-projects { project-id: project-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get client project)) err-unauthorized)
    (ok (map-set packaging-projects
      { project-id: project-id }
      (merge project { design-approved: true, status: "approved" })
    ))
  )
)

(define-public (start-production (project-id uint))
  (let
    (
      (project (unwrap! (map-get? packaging-projects { project-id: project-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get client project)) err-unauthorized)
    (asserts! (get design-approved project) err-invalid-status)
    (ok (map-set packaging-projects
      { project-id: project-id }
      (merge project { production-started: true, status: "production" })
    ))
  )
)

(define-public (add-quality-check
  (project-id uint)
  (check-sequence uint)
  (check-type (string-ascii 30))
  (result bool)
  (notes-hash (string-ascii 64)))
  (let
    (
      (project (unwrap! (map-get? packaging-projects { project-id: project-id }) err-not-found))
    )
    (asserts! (get production-started project) err-invalid-status)
    (ok (map-set quality-checks
      { project-id: project-id, check-sequence: check-sequence }
      {
        inspector: tx-sender,
        check-type: check-type,
        result: result,
        notes-hash: notes-hash,
        timestamp: stacks-block-height
      }
    ))
  )
)

(define-public (certify-quality (project-id uint))
  (let
    (
      (project (unwrap! (map-get? packaging-projects { project-id: project-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (get production-started project) err-invalid-status)
    (ok (map-set packaging-projects
      { project-id: project-id }
      (merge project { quality-certified: true, status: "completed" })
    ))
  )
)

(define-read-only (get-project (project-id uint))
  (ok (map-get? packaging-projects { project-id: project-id }))
)

(define-read-only (get-material-spec (project-id uint))
  (ok (map-get? material-specifications { project-id: project-id }))
)

(define-read-only (get-quality-check (project-id uint) (check-sequence uint))
  (ok (map-get? quality-checks { project-id: project-id, check-sequence: check-sequence }))
)

(define-read-only (get-designer-info (designer principal))
  (ok (map-get? designers { designer: designer }))
)
