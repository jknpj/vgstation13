/obj/item/clockwork_component
	name = "clockwork component"
	desc = "A piece of Ratvar's decayed body."
	icon = 'icons/obj/clockwork/items.dmi'
	icon_state = "belligerent_eye"
	w_class = W_CLASS_TINY
	var/id = null
	var/plain_role = ""

/obj/item/clockwork_component/belligerent
	name = "belligerent eye"
	desc = "The watchful eye of the Clockwork Justiciar. It is meant for offense."
	icon_state = "belligerent_eye"
	id = CLOCK_BELLIGERENT
	plain_role = "offense"

/obj/item/clockwork_component/vanguard
	name = "vanguard cogwheel"
	desc = "A sturdy gear from Ratvar's frame. It is meant for defense."
	icon_state = "vanguard_cogwheel"
	id = CLOCK_VANGUARD
	plain_role = "defense"

/obj/item/clockwork_component/geis
	name = "geis capacitor"
	desc = "A humming brass capacitor. It is meant for binding and conversion."
	icon_state = "geis_capacitor"
	id = CLOCK_GEIS
	plain_role = "binding and conversion"

/obj/item/clockwork_component/replicant
	name = "replicant alloy"
	desc = "A malleable shard of brass. It is meant for construction."
	icon_state = "replicant_alloy"
	id = CLOCK_REPLICANT
	plain_role = "construction"

/obj/item/clockwork_component/hierophant
	name = "hierophant ansible"
	desc = "A brass relay that carries whispers. It is meant for signals."
	icon_state = "hierophant_ansible"
	id = CLOCK_HIEROPHANT
	plain_role = "signals"
