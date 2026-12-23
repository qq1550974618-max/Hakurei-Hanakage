// Closed interior and the sheltered gallery under the main eave. Independent
// of eye, view-space clipping and depth-map filtering at eaves and joins.
bool in_haiden(vec3 loc){
	if(loc.y>4.24||loc.z> -12.71||loc.z< -23.16)return false;
	return abs(loc.x)<5.68 || (abs(loc.x)<6.24 && loc.z< -13.13 && loc.z> -22.68);
}
