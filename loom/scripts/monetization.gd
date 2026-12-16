extends Node
## Post-launch monetization hooks (IAP + rewarded ad stubs).
## Zero interstitials during gameplay. Offline-safe stubs.

signal rewarded_ad_completed(reward_type: String)
signal iap_purchased(product_id: String)

const PRODUCT_AD_FREE := "loom_ad_free_399"
const PRODUCT_PATTERN_PACK := "loom_pattern_pack_50"


func show_rewarded_ad(reward_type: String) -> void:
	# Ad-free users receive skip / extra fray immediately without ad.
	if GameState.ad_free:
		rewarded_ad_completed.emit(reward_type)
		return
	# Post-launch: wire Google Play Billing / AdMob rewarded SDK here.
	# Offline stub grants reward cleanly for local testing.
	rewarded_ad_completed.emit(reward_type)


func purchase_iap(product_id: String) -> void:
	if product_id == PRODUCT_AD_FREE:
		GameState.ad_free = true
		GameState.save_game()
		iap_purchased.emit(product_id)
	elif product_id == PRODUCT_PATTERN_PACK:
		GameState.pattern_pack_unlocked = true
		GameState.save_game()
		iap_purchased.emit(product_id)
