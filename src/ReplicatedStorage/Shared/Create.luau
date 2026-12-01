-- Create (ModuleScript) · ReplicatedStorage/Shared/Create
-- Kleiner Helfer, um Instanzen kompakt zu bauen (Server & Client).
--   Create("Part", { Size = Vector3.new(4, 1, 4), Anchored = true, Parent = workspace })
-- Sonder-Schlüssel: Attributes = { Name = Wert }, Tags = { "Tag" }
-- Kinder als Array im 3. Parameter. Parent wird immer zuletzt gesetzt (schneller & sicherer).

return function(className: string, props: { [string]: any }?, children: { Instance }?): any
	local instance: any = Instance.new(className)
	local parent = nil
	if props then
		for key, value in props do
			if key == "Parent" then
				parent = value
			elseif key == "Attributes" then
				for name, attributeValue in value do
					instance:SetAttribute(name, attributeValue)
				end
			elseif key == "Tags" then
				for _, tag in value do
					instance:AddTag(tag)
				end
			else
				instance[key] = value
			end
		end
	end
	if children then
		for _, child in children do
			child.Parent = instance
		end
	end
	if parent then
		instance.Parent = parent
	end
	return instance
end
