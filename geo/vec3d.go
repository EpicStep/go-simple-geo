package geo

import (
	"math"
)

// Vec3d is a 3D floating point structure.
type Vec3d struct {
	X, Y, Z float64
}

// SquareDistance return a square of the distance between two vectors.
func (vec *Vec3d) SquareDistance(v *Vec3d) float64 {
	dx, dy, dz := vec.X-v.X, vec.Y-v.Y, vec.Z-v.Z

	return dx*dx + dy*dy + dz*dz
}

// ToVec3d return Vec3d from Coordinates.
func (c *Coordinates) ToVec3d() *Vec3d {
	r := math.Cos(c.Latitude)

	return &Vec3d{
		X: math.Cos(c.Longitude) * r,
		Y: math.Sin(c.Longitude) * r,
		Z: math.Sin(c.Latitude),
	}
}
