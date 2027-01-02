// Stacks made in a colour are given it before they are placed, so that they only ever merge into piles of the same colour
/proc/drop_dyed_stack(stack_type, atom/loc, amount, stack_color)
	var/obj/item/stack/S
	while(amount > 0)
		S = new stack_type(null)
		S.set_amount(min(amount, S.max_amount))
		amount -= S.amount
		S.color = stack_color
		S.update_icon()
		S.forceMove(loc)
	return S

/obj/item/stack/sheet/wool
	name = "wool"
	desc = "A tuft of fleece, clipped and ready to be spun."
	singular_name = "tuft of wool"
	icon = 'goon/icons/obj/ranch/yarn_and_wool.dmi'
	icon_state = "wool-white"
	item_state = "sheet-cloth"
	flammable = TRUE
	siemens_coefficient = 0.2
	w_type = RECYK_FABRIC
	starting_materials = list(MAT_FABRIC = CC_PER_SHEET_FABRIC)
	mat_type = MAT_FABRIC
	perunit = CC_PER_SHEET_FABRIC
	color = RANCH_WOOL_WHITE

/obj/item/stack/sheet/wool/can_stack_with(obj/item/other_stack)
	if(ispath(other_stack))
		var/obj/item/stack/sheet/wool/wool_type = other_stack
		return ..() && uppertext(color) == uppertext(initial(wool_type.color))
	return ..() && color == other_stack.color

// Yarn is cloth as far as needles and sewing machines are concerned, but it only ever makes the knitted things
/obj/item/stack/sheet/cloth/yarn
	name = "yarn"
	desc = "Wool spun into yarn."
	singular_name = "length of yarn"
	icon = 'goon/icons/obj/ranch/yarn_and_wool.dmi'
	icon_state = "yarn-ball-white"
	color = RANCH_WOOL_WHITE

/obj/item/stack/sheet/cloth/yarn/recipes_for_context()
	return in_needles_or_machine() ? yarn_recipes_with_tool : null

/obj/item/stack/sheet/cloth/yarn/list_recipes(mob/user, recipes_sublist)
	if(!in_needles_or_machine())
		to_chat(user, "<span class='notice'>Yarn is no use on its own. It wants knitting needles or a sewing machine.</span>")
	..()

/obj/item/stack/sheet/cloth/yarn/craft_hint()
	return "Spun and ready to be knitted into something warm."

/obj/item/stack/sheet/cloth/yarn/update_icon()
	if(amount <= RANCH_YARN_BALL_MAX)
		icon_state = "yarn-ball-white"
		name = "yarn ball"
	else
		icon_state = "yarn-roll-white"
		name = "yarn roll"
