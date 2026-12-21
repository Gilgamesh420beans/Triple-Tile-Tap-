extends Node
## Rewarded ads (Google AdMob) and the purchases (Apple StoreKit 2):
## ad-free for 1 year, ad-free for 10 years, and a permanent 6th tray slot.
##
## LIVE MODE — on iPhone, once both plugins are installed (see the setup guide):
##   ads:       "AdMob" plugin by Poing Studios      (addons/admob)
##   purchases: "Godot IAP" (godot-iap, StoreKit 2)  (addons/godot-iap)
## TEST MODE — everywhere else (Windows, the editor, or before the plugins are
##   installed): a pretend ad with a 3-second countdown and pretend purchases,
##   so every button and flow can be tested without any accounts. No money moves.
##
## The plugins are looked up by name at run time, so this file works with or
## without them installed.
##
## >>> Before publishing, replace the values marked REPLACE. <<<

signal changed  # ad-free status or prices changed

# REPLACE: your App Store Connect product IDs (they must match exactly)
const PRODUCT_YEAR := "com.yourname.tripletiletap.adfree.year"     # auto-renewable subscription, 1 year
const PRODUCT_TEN := "com.yourname.tripletiletap.adfree.10years"   # non-renewing subscription
const PRODUCT_SLOT := "com.yourname.tripletiletap.slot6"           # non-consumable: 6th tray slot forever

# REPLACE: your AdMob rewarded ad unit ID for iOS. This one is Google's test unit,
# which always shows a test ad. Keep it while testing; never tap your own live ads.
const REWARDED_UNIT_IOS := "ca-app-pub-3940256099942544/1712485313"

# Privacy policy page on GitHub Pages (from docs/privacy.md in the repository).
# Works once Pages is turned on for the repository (setup guide, Step 6b).
const PRIVACY_URL := "https://gilgamesh420beans.github.io/Triple-Tile-Tap-/privacy"
# Apple's standard Terms of Use (EULA). Fine to keep unless you write your own.
const TERMS_URL := "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/"

const YEAR_SECONDS := 365.25 * 86400.0
const TEN_YEARS := 10.0 * 365.25 * 86400.0

var live_ads := false
var live_iap := false
var prices := {PRODUCT_YEAR: "$0.99", PRODUCT_TEN: "$9.99", PRODUCT_SLOT: "$1.99"}

var _rewarded = null          # the loaded AdMob rewarded ad, if any
var _ads_started := false
var _iap = null               # GodotIapPlugin autoload
var _types = null             # godot-iap types script
var _ump = null               # AdMob User Messaging Platform (consent)
var _on_done := Callable()    # told whether the purchase in progress went through


func _ready() -> void:
	_setup.call_deferred()


func _exit_tree() -> void:
	if _rewarded != null and _rewarded.has_method("destroy"):
		_rewarded.destroy()
	_rewarded = null


func _setup() -> void:
	if OS.has_feature("ios"):
		_setup_iap()
		if not ads_removed():
			_setup_ads()


# ---------------------------------------------------------------- status

func ads_removed() -> bool:
	var now := Time.get_unix_time_from_system()
	return now < maxf(Settings.adfree_year_until, Settings.adfree_ten_until)


func status_text() -> String:
	var until := maxf(Settings.adfree_year_until, Settings.adfree_ten_until)
	if Time.get_unix_time_from_system() >= until:
		return "Ads are on. Watch a short ad to use your powerup each level (one per level)."
	var d := Time.get_date_dict_from_unix_time(int(until))
	var months := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	var renews := " (renews automatically)" if Settings.adfree_year_until >= Settings.adfree_ten_until else ""
	return "You're ad-free until %d %s %d%s. Your powerup each level is free, no ads." % [d["day"], months[d["month"] - 1], d["year"], renews]


# ---------------------------------------------------------------- rewarded ads

## Shows a rewarded ad and calls on_reward() if the player earns it.
## Ad-free players and dev mode get the reward straight away.
func reward(host: Node, what: String, on_reward: Callable) -> void:
	if ads_removed() or Settings.dev_mode:
		on_reward.call()
		return
	if live_ads:
		_show_live_ad(host, on_reward)
	else:
		_show_test_ad(host, what, on_reward)


func _show_test_ad(host: Node, what: String, on_reward: Callable) -> void:
	var o := Overlay.make("Advert", "TEST MODE: this stands in for a real video ad. On iPhone, a real AdMob ad plays here.\n\nReward: %s" % what)
	var count := UI.label("3", 120, true, UI.ACCENT)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	o.box.add_child(count)
	var collect := o.add_button("Collect reward", func():
		o.close()
		on_reward.call(), true)
	collect.disabled = true
	o.add_button("Close without reward", o.close)
	host.add_overlay(o)
	for i in [2, 1, 0]:
		await get_tree().create_timer(1.0).timeout
		if not is_instance_valid(o):
			return
		count.text = str(i) if i > 0 else "Done"
	collect.disabled = false


func _setup_ads() -> void:
	var mobile_ads = _cls("MobileAds")
	if mobile_ads == null:
		return  # plugin not installed: stay in test mode
	live_ads = true
	# Consent first (GDPR/ATT). The plugin's User Messaging Platform shows the
	# consent form and Apple's tracking prompt when required. If anything goes
	# wrong, ads start anyway after 6 seconds (non-personalised where required).
	get_tree().create_timer(6.0).timeout.connect(_start_ads)
	var ump = _cls("UserMessagingPlatform")
	var params_cls = _cls("ConsentRequestParameters")
	if ump == null or params_cls == null:
		_start_ads()
		return
	_ump = ump
	ump.consent_information.update(params_cls.new(), _on_consent_updated, _on_consent_failed)


func _on_consent_updated() -> void:
	if _ump.consent_information.get_is_consent_form_available():
		_ump.load_consent_form(_on_consent_form_loaded, _on_consent_failed)
	else:
		_start_ads()


func _on_consent_form_loaded(form) -> void:
	form.show(_on_consent_failed)  # called when the form closes, with or without an error


func _on_consent_failed(_err = null) -> void:
	_start_ads()


func _start_ads() -> void:
	if _ads_started:
		return
	_ads_started = true
	_limit_ad_content()
	_cls("MobileAds").initialize()
	_load_rewarded()


## Only allow ads rated G (general audiences). MA-rated ads, which include
## gambling, alcohol and sexual content, are never requested. This is set in
## the app as well as in the AdMob website, so it applies even if the website
## setting is changed by mistake. Also block categories in AdMob's
## Blocking controls (see the setup guide).
const MAX_AD_RATING := "G"


func _limit_ad_content() -> void:
	var rc_cls = _cls("RequestConfiguration")
	var mobile_ads = _cls("MobileAds")
	if rc_cls == null or mobile_ads == null:
		return
	var rc = rc_cls.new()
	if "max_ad_content_rating" in rc:
		rc.max_ad_content_rating = MAX_AD_RATING
	if mobile_ads.has_method("set_request_configuration"):
		mobile_ads.set_request_configuration(rc)


func _load_rewarded() -> void:
	var cb = _cls("RewardedAdLoadCallback").new()
	cb.on_ad_loaded = func(ad): _rewarded = ad
	cb.on_ad_failed_to_load = func(_err):
		_rewarded = null
		get_tree().create_timer(30.0).timeout.connect(_load_rewarded)
	_cls("RewardedAdLoader").new().load(REWARDED_UNIT_IOS, _cls("AdRequest").new(), cb)


func _show_live_ad(host: Node, on_reward: Callable) -> void:
	if _rewarded == null:
		var o := Overlay.make("No ad right now", "There isn't an ad ready yet. Please try again in a moment.")
		o.add_button("OK", o.close, true)
		host.add_overlay(o)
		if _ads_started:
			_load_rewarded()
		return
	var state := {"earned": false}  # lambdas copy plain variables, so share a dictionary
	var ad = _rewarded
	_rewarded = null
	var fsc = _cls("FullScreenContentCallback").new()
	fsc.on_ad_dismissed_full_screen_content = func():
		ad.destroy()
		_load_rewarded()
		if state["earned"]:
			on_reward.call()
	fsc.on_ad_failed_to_show_full_screen_content = func(_err):
		ad.destroy()
		_load_rewarded()
	ad.full_screen_content_callback = fsc
	var listener = _cls("OnUserEarnedRewardListener").new()
	listener.on_user_earned_reward = func(_item): state["earned"] = true
	ad.show(listener)


# ---------------------------------------------------------------- purchases

func _setup_iap() -> void:
	_iap = get_node_or_null("/root/GodotIapPlugin")
	if _iap == null or not ResourceLoader.exists("res://addons/godot-iap/types.gd"):
		return  # plugin not installed: stay in test mode
	_types = load("res://addons/godot-iap/types.gd")
	_iap.purchase_updated.connect(_on_purchase_updated)
	_iap.purchase_error.connect(_on_purchase_error)
	if not _iap.init_connection():
		return
	live_iap = true
	var req = _types.ProductRequest.new()
	var skus: Array[String] = [PRODUCT_YEAR, PRODUCT_TEN, PRODUCT_SLOT]
	req.skus = skus
	req.type = _types.ProductQueryType.ALL
	for p in _iap.fetch_products(req):
		var id: String = _field(p, ["id", "product_id", "productId"], "")
		var price: String = _field(p, ["display_price", "displayPrice"], "")
		if id != "" and price != "":
			prices[id] = price
	refresh_entitlements()
	changed.emit()


## Re-reads what the player owns from Apple and updates the ad-free dates.
func refresh_entitlements() -> void:
	if not live_iap:
		return
	var year_until := 0.0
	var subs: Array[String] = [PRODUCT_YEAR]
	for s in _iap.get_active_subscriptions(subs):
		if _field(s, ["is_active", "isActive"], false):
			year_until = maxf(year_until, _seconds(_field(s, ["expiration_date_ios", "expirationDateIOS"], 0.0)))
	Settings.adfree_year_until = year_until
	for p in _iap.get_available_purchases():
		_grant(p, false)
	Settings.save()
	changed.emit()


## on_done(bought: bool) is called once the purchase finishes or is cancelled.
func buy(host: Node, product_id: String, on_done := Callable()) -> void:
	_on_done = on_done
	if not live_iap:
		_test_purchase(host, product_id)
		return
	var props = _types.RequestPurchaseProps.new()
	props.type = _types.ProductQueryType.SUBS if product_id == PRODUCT_YEAR else _types.ProductQueryType.IN_APP
	props.request = _types.RequestPurchasePropsByPlatforms.new()
	props.request.apple = _types.RequestPurchaseIOSProps.new()
	props.request.apple.sku = product_id
	_iap.request_purchase(props)


func restore(host: Node) -> void:
	if live_iap:
		_iap.restore_purchases()
		refresh_entitlements()
	var o := Overlay.make("Restore purchases", status_text() if live_iap else "TEST MODE: nothing to restore.")
	o.add_button("OK", o.close, true)
	host.add_overlay(o)


func _on_purchase_updated(p) -> void:
	var state := str(_field(p, ["purchaseState", "purchase_state"], "")).to_lower()
	if state != "" and state != "purchased":
		return  # pending (e.g. Ask to Buy): wait for the next update
	_grant(p, true)
	if _iap.has_method("finish_transaction_dict") and p is Dictionary:
		_iap.finish_transaction_dict(p, false)
	refresh_entitlements()
	_finish(true)


func _on_purchase_error(err) -> void:
	push_warning("Purchase error: %s" % str(err))  # includes the player cancelling
	_finish(false)


func _finish(bought: bool) -> void:
	var cb := _on_done
	_on_done = Callable()
	if cb.is_valid():  # false if the screen that asked has closed since
		cb.call(bought)


func _grant(p, fresh: bool) -> void:
	var id: String = _field(p, ["productId", "product_id", "id"], "")
	var when := _seconds(_field(p, ["transactionDate", "transaction_date"], 0.0))
	if when <= 0.0:
		when = Time.get_unix_time_from_system()
	if id == PRODUCT_SLOT:
		Settings.slot6_owned = true  # non-consumable: restored on every device
	elif id == PRODUCT_TEN:
		Settings.adfree_ten_until = maxf(Settings.adfree_ten_until, when + TEN_YEARS)
	elif id == PRODUCT_YEAR and fresh:
		Settings.adfree_year_until = maxf(Settings.adfree_year_until, when + YEAR_SECONDS)
	Settings.save()
	changed.emit()


func _test_purchase(host: Node, product_id: String) -> void:
	var name: String = {PRODUCT_YEAR: "Ad-free for 1 year", PRODUCT_TEN: "Ad-free for 10 years", PRODUCT_SLOT: "6th tray slot, forever"}[product_id]
	var o := Overlay.make("Test purchase", "TEST MODE: no money is charged.\n\n%s · %s" % [name, prices[product_id]])
	o.add_button("Buy (test)", func():
		o.close()
		_grant({"productId": product_id, "transactionDate": Time.get_unix_time_from_system()}, true)
		_finish(true), true)
	o.add_button("Cancel", func():
		o.close()
		_finish(false))
	host.add_overlay(o)


# ---------------------------------------------------------------- the store pop-up

func open_store(host: Node) -> void:
	var o := Overlay.make("Shop")
	var status := UI.label(status_text(), 26, false, UI.SOFT)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	o.box.add_child(status)
	o.add_button("Ad-free for 1 year · %s" % prices[PRODUCT_YEAR], func():
		o.close()
		buy(host, PRODUCT_YEAR), true)
	o.add_button("Ad-free for 10 years · %s" % prices[PRODUCT_TEN], func():
		o.close()
		buy(host, PRODUCT_TEN), true)
	if not Settings.slot6_owned:
		o.add_button("6th tray slot, forever · %s" % prices[PRODUCT_SLOT], func():
			o.close()
			buy(host, PRODUCT_SLOT), true)
	var terms := UI.label("6th slot: paid once, every level starts with 6 tray slots instead of 5.\n1 year: a subscription that renews automatically each year at the same price until you cancel. Cancel any time in Settings > your name > Subscriptions, at least 24 hours before it renews.\n10 years: paid once, never renews, ad-free for 10 years from the purchase date.", 20, false, UI.SOFT)
	terms.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	o.box.add_child(terms)
	o.add_button("Restore purchases", func():
		o.close()
		restore(host))
	var links := HBoxContainer.new()
	links.add_theme_constant_override("separation", 12)
	var priv := UI.button("Privacy", false, func(): OS.shell_open(PRIVACY_URL))
	priv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tos := UI.button("Terms of Use", false, func(): OS.shell_open(TERMS_URL))
	tos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	links.add_child(priv)
	links.add_child(tos)
	o.box.add_child(links)
	o.add_button("Close", o.close)
	host.add_overlay(o)


# ---------------------------------------------------------------- helpers

## Finds a plugin class (e.g. "MobileAds") by name without referring to it
## directly, so the game still runs when the plugin isn't installed.
func _cls(class_name_: String):
	for c in ProjectSettings.get_global_class_list():
		if c["class"] == class_name_:
			return load(c["path"])
	return null


func _field(o, names: Array, fallback):
	for n in names:
		if o is Dictionary and o.has(n):
			return o[n]
		if o is Object and n in o:
			return o.get(n)
	return fallback


## StoreKit dates may come in seconds or milliseconds; return seconds.
func _seconds(v) -> float:
	var f := float(v)
	return f / 1000.0 if f > 100000000000.0 else f
