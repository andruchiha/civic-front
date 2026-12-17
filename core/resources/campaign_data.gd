class_name CampaignData
extends Resource
## Define una campaña de la saga Civic Front (ej. Caracas: Era Chávez / Era Maduro, Madrid, Santiago).

@export var campaign_id: StringName = &"caracas_era_chavez"
@export var city_name: String = "Caracas"
@export var era_title: String = "Campana 1: Era Chavez"
@export_multiline var description: String = "Primer distrito de resistencia ciudadana en Caracas."
@export var districts: Array[Resource] = []
