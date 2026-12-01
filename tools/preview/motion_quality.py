"""Motion acceptance gate, independent from texture/timing/hash correctness.

Visual anatomy cannot be proven by one connected-component scalar. A recorded
structural failure always blocks delivery, and reviews are bound to atlas bytes.
"""
# Owner 5A (2026-11-14 / 2026-12-01): perspective_turns is NOT required for new characters (instant_flip default).
# Characters that explicitly declare a turn clip / burrow_turn or explicitly record perspective_turns=False are still validated below.
REQUIRED_CHECKS={'body_connections','whole_pose_sequence','phase_timing','three_backgrounds'}
ALLOWED_METHODS={'imagegen_complete_body_keyframes','image_to_video','existing_complete_source_frames'}

def _has_stationary_front_exemption(review, render_contract):
    if not render_contract:
        return False
    loc = render_contract.get('locomotion', {})
    facing = render_contract.get('facing', {})
    return bool(
        loc.get('kind') == 'stationary'
        and loc.get('clip') == 'idle'
        and loc.get('allow_turn_or_flip') is False
        and render_contract.get('body_clips') == ['idle']
        and facing.get('camera_view') == 'front_only'
        and facing.get('directions') == ['front']
        and facing.get('owner_instruction')
        and review.get('not_applicable_checks', {}).get('perspective_turns')
    )

def _has_instant_flip_exemption(review, render_contract):
    if not render_contract:
        return False
    turning = render_contract.get('turning', {})
    return bool(
        turning.get('method') == 'instant_flip'
        and turning.get('clip') is None
        and review.get('not_applicable_checks', {}).get('perspective_turns')
    )

def assess_motion_quality(review, atlas_sha256, render_contract=None):
    errors=[]
    if not review:
        return {'ok_for_human_test':False,'release_approved':False,'status':'pending_visual_review','errors':['Motion review is missing.']}
    if review.get('status') in {'fail','failed','rejected'}:
        errors.append('Motion FAIL: structural/turning defect remains recorded.')
    if review.get('method') not in ALLOWED_METHODS:
        errors.append('Motion FAIL: method is missing or uses rejected cut-part/warp motion.')
    if review.get('atlas_sha256')!=atlas_sha256:
        errors.append('Motion review is stale: atlas SHA-256 changed.')
    checks=review.get('checks',{})
    if checks.get('character_identity') is False:
        errors.append('Character identity FAIL: clip does not match the canonical character master.')
    for name in sorted(REQUIRED_CHECKS):
        if checks.get(name) is not True:
            errors.append('Motion review pending/FAIL: '+name)

    # Validate turning ONLY when the character declares a turn contract or explicitly records perspective_turns=False
    turning = render_contract.get('turning', {}) if render_contract else {}
    turn_method = turning.get('method')
    turn_clip = turning.get('clip')
    if turn_method == 'burrow_reorient_while_hidden':
        burrow = render_contract.get('chilopoda', {}).get('burrow_turn', {}) if render_contract else {}
        if not (turning.get('owner_instruction') and burrow.get('relocate') is False and burrow.get('hidden_start_tick', 0) < burrow.get('emerge_start_tick', 0)):
            errors.append('Motion review pending/FAIL: perspective_turns')
        elif checks.get('burrow_turn_bidirectional') is not True:
            errors.append('Motion review pending/FAIL: burrow_turn_bidirectional')
    elif turn_clip is not None and turn_method != 'instant_flip':
        if checks.get('perspective_turns') is not True:
            errors.append('Motion review pending/FAIL: perspective_turns')
    elif checks.get('perspective_turns') is False:
        if not (_has_stationary_front_exemption(review, render_contract) or _has_instant_flip_exemption(review, render_contract)):
            errors.append('Motion review pending/FAIL: perspective_turns')

    if review.get('unresolved_structural_failures'):
        errors.append('Motion FAIL: unresolved structural failures exist.')
    if review.get('status') not in {'reviewed_pending_owner','owner_approved'}:
        errors.append('Motion review has not reached reviewable status.')
    return {'ok_for_human_test':not errors,'release_approved':not errors and review.get('status')=='owner_approved',
            'status':review.get('status','pending_visual_review'),'errors':errors}
