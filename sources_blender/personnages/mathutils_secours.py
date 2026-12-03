# OrbMeka 0.0.8.74 (pour le travail depuis le cloud, où Blender n'existe pas) : le peu de « mathutils » (vecteurs, quaternions,
# matrices 3 × 3 de Blender) dont animer_personnages.py a besoin, en Python pur. Mêmes noms, mêmes conventions que dans
# Blender (quaternion : w, x, y, z ; « @ » : composer ou appliquer), pour que le script donne le même fichier avec ou
# sans Blender. Utilisé seulement quand Blender n'est pas là :
#   py -I sources_blender/personnages/animer_personnages.py
import math


class Vector:
    __slots__ = ("x", "y", "z")

    def __init__(self, values=(0.0, 0.0, 0.0)):
        self.x, self.y, self.z = (float(v) for v in values)

    def __iter__(self):
        return iter((self.x, self.y, self.z))

    def __getitem__(self, index):
        return (self.x, self.y, self.z)[index]

    def copy(self):
        return Vector((self.x, self.y, self.z))

    def __add__(self, other):
        return Vector((self.x + other.x, self.y + other.y, self.z + other.z))

    def __sub__(self, other):
        return Vector((self.x - other.x, self.y - other.y, self.z - other.z))

    def __neg__(self):
        return Vector((-self.x, -self.y, -self.z))

    def __mul__(self, number):
        return Vector((self.x * number, self.y * number, self.z * number))

    __rmul__ = __mul__

    def __truediv__(self, number):
        return Vector((self.x / number, self.y / number, self.z / number))

    def dot(self, other):
        return self.x * other.x + self.y * other.y + self.z * other.z

    def cross(self, other):
        return Vector((self.y * other.z - self.z * other.y, self.z * other.x - self.x * other.z, self.x * other.y - self.y * other.x))

    @property
    def length(self):
        return math.sqrt(self.dot(self))

    def normalized(self):
        size = self.length
        return self / size if size > 0.0 else Vector()

    def lerp(self, other, t):
        return self + (other - self) * t

    def slerp(self, other, t, fallback=None):
        """D'une direction à l'autre en tournant (les longueurs aussi sont mêlées)."""
        a, b = self.normalized(), other.normalized()
        cosine = max(-1.0, min(1.0, a.dot(b)))
        angle = math.acos(cosine)
        size = self.length + (other.length - self.length) * t
        if angle < 1e-6:
            return self.lerp(other, t)
        if math.pi - angle < 1e-6:
            if fallback is not None:
                return fallback
            raise ValueError("directions opposées")
        sine = math.sin(angle)
        made = a * (math.sin((1.0 - t) * angle) / sine) + b * (math.sin(t * angle) / sine)
        return made * size

    def rotation_difference(self, other):
        """La plus petite rotation qui amène cette direction sur l'autre."""
        a, b = self.normalized(), other.normalized()
        cosine = max(-1.0, min(1.0, a.dot(b)))
        axis = a.cross(b)
        if axis.length < 1e-9:
            if cosine > 0.0:
                return Quaternion()
            # Opposées : un demi-tour autour d'un axe perpendiculaire.
            side = a.cross(Vector((1.0, 0.0, 0.0)))
            if side.length < 1e-6:
                side = a.cross(Vector((0.0, 1.0, 0.0)))
            return Quaternion(side.normalized(), math.pi)
        return Quaternion(axis.normalized(), math.acos(cosine))


class Quaternion:
    __slots__ = ("w", "x", "y", "z")

    def __init__(self, first=None, angle=None):
        if first is None:
            self.w, self.x, self.y, self.z = 1.0, 0.0, 0.0, 0.0
        elif angle is None:
            self.w, self.x, self.y, self.z = (float(v) for v in first)
        else:
            axis = first.normalized() if isinstance(first, Vector) else Vector(first).normalized()
            half = angle * 0.5
            sine = math.sin(half)
            self.w, self.x, self.y, self.z = math.cos(half), axis.x * sine, axis.y * sine, axis.z * sine

    def copy(self):
        return Quaternion((self.w, self.x, self.y, self.z))

    def __matmul__(self, other):
        if isinstance(other, Quaternion):
            return Quaternion((
                self.w * other.w - self.x * other.x - self.y * other.y - self.z * other.z,
                self.w * other.x + self.x * other.w + self.y * other.z - self.z * other.y,
                self.w * other.y - self.x * other.z + self.y * other.w + self.z * other.x,
                self.w * other.z + self.x * other.y - self.y * other.x + self.z * other.w,
            ))
        # Un vecteur : le tourner.
        axis = Vector((self.x, self.y, self.z))
        first = axis.cross(other)
        second = axis.cross(first)
        return other + first * (2.0 * self.w) + second * 2.0

    def inverted(self):
        size = self.w * self.w + self.x * self.x + self.y * self.y + self.z * self.z
        return Quaternion((self.w / size, -self.x / size, -self.y / size, -self.z / size))

    def normalized(self):
        size = math.sqrt(self.w * self.w + self.x * self.x + self.y * self.y + self.z * self.z)
        return Quaternion((self.w / size, self.x / size, self.y / size, self.z / size))

    @property
    def angle(self):
        return 2.0 * math.acos(max(-1.0, min(1.0, self.w)))

    def slerp(self, other, t):
        cosine = self.w * other.w + self.x * other.x + self.y * other.y + self.z * other.z
        sign = 1.0
        if cosine < 0.0:
            cosine, sign = -cosine, -1.0
        if cosine > 0.999999:
            a, b = 1.0 - t, t
        else:
            angle = math.acos(cosine)
            sine = math.sin(angle)
            a, b = math.sin((1.0 - t) * angle) / sine, math.sin(t * angle) / sine
        b *= sign
        return Quaternion((self.w * a + other.w * b, self.x * a + other.x * b, self.y * a + other.y * b, self.z * a + other.z * b))

    def to_matrix(self):
        w, x, y, z = self.w, self.x, self.y, self.z
        return Matrix((
            (1.0 - 2.0 * (y * y + z * z), 2.0 * (x * y - z * w), 2.0 * (x * z + y * w)),
            (2.0 * (x * y + z * w), 1.0 - 2.0 * (x * x + z * z), 2.0 * (y * z - x * w)),
            (2.0 * (x * z - y * w), 2.0 * (y * z + x * w), 1.0 - 2.0 * (x * x + y * y)),
        ))


class _Columns:
    def __init__(self, matrix):
        self._matrix = matrix

    def __getitem__(self, index):
        return Vector(tuple(row[index] for row in self._matrix.rows))


class Matrix:
    """Matrice 3 × 3, donnée par ses lignes."""

    def __init__(self, rows):
        self.rows = [[float(v) for v in row] for row in rows]

    @staticmethod
    def Rotation(angle, size, axis):
        return Quaternion(Vector({"X": (1, 0, 0), "Y": (0, 1, 0), "Z": (0, 0, 1)}[axis]), angle).to_matrix()

    @property
    def col(self):
        return _Columns(self)

    def transposed(self):
        return Matrix(tuple(zip(*self.rows)))

    def inverted(self):
        (a, b, c), (d, e, f), (g, h, i) = self.rows
        det = a * (e * i - f * h) - b * (d * i - f * g) + c * (d * h - e * g)
        return Matrix((
            ((e * i - f * h) / det, (c * h - b * i) / det, (b * f - c * e) / det),
            ((f * g - d * i) / det, (a * i - c * g) / det, (c * d - a * f) / det),
            ((d * h - e * g) / det, (b * g - a * h) / det, (a * e - b * d) / det),
        ))

    def __matmul__(self, other):
        if isinstance(other, Matrix):
            columns = list(zip(*other.rows))
            return Matrix(tuple(tuple(sum(x * y for x, y in zip(row, column)) for column in columns) for row in self.rows))
        return Vector(tuple(row[0] * other.x + row[1] * other.y + row[2] * other.z for row in self.rows))

    def to_quaternion(self):
        (a, b, c), (d, e, f), (g, h, i) = self.rows
        trace = a + e + i
        if trace > 0.0:
            s = math.sqrt(trace + 1.0) * 2.0
            made = Quaternion((0.25 * s, (h - f) / s, (c - g) / s, (d - b) / s))
        elif a > e and a > i:
            s = math.sqrt(1.0 + a - e - i) * 2.0
            made = Quaternion(((h - f) / s, 0.25 * s, (b + d) / s, (c + g) / s))
        elif e > i:
            s = math.sqrt(1.0 + e - a - i) * 2.0
            made = Quaternion(((c - g) / s, (b + d) / s, 0.25 * s, (f + h) / s))
        else:
            s = math.sqrt(1.0 + i - a - e) * 2.0
            made = Quaternion(((d - b) / s, (c + g) / s, (f + h) / s, 0.25 * s))
        return made.normalized()
