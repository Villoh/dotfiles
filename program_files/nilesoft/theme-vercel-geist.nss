// Vercel Geist palette (dark): seeded into %LOCALAPPDATA%
ilesoft-theme	heme.nss when missing
theme
{
	name = "modern"

	view = view.small

	background
	{
		color = #0a0a0a
		opacity = 100
		// effect = 2
	}

	item
	{
		opacity = 100

		prefix = 1

		text
		{
			normal = #ededed
			select = #ededed
			normal-disabled = #00ac3a
			select-disabled = #00ac3a
		}

		back
		{
			select = #1f1f1f
			select-disabled = #0a0a0a
		}
	}

	// font
	// {
	// 	size = 14
	// 	name = "Segoe UI Variable Text"
	// 	weight = 2
	// 	italic = 0
	// }

	border
	{
		enabled = true
		size = 1
		color = #c472fb
		opacity = 100
		radius = 2
	}

	shadow
	{
		enabled = true
		size = 5
		opacity = 5
		color = #0a0a0a
	}

	separator
	{
		size = 1
		color = #1f1f1f
	}

	symbol
	{
		normal = #c472fb
		select = #52a8ff
		normal-disabled = #00ac3a
		select-disabled = #00ac3a
	}

	image
	{
		enabled = true
		color = [#ededed, #c472fb, #0a0a0a]
	}
}
