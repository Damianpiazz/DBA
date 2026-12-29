# MongoDB Cheatsheet

Referencia rápida de comandos de MongoDB: servidor, shell, CRUD, operadores, agregación y usuarios.

```bash
mongod --port 27017 --dbpath /data
$ mongo
$ mongo --versión
$ mongo --host 10.10.8.1 --port 27017
	> help
	> quit()
```

use Ejemplos
show dbs
db

db.shutdownServer()
db.dropDatabase()
db.createCollection(‘Peliculas’)
show collections
db.Peliculas.drop()

db.Peliculas.insert({})
db.Peliculas.insert({'test': 123})
db.Peliculas.insert({‘otro’: false})
db.Peliculas.insertMany([{…}, {…}, {…}])

mongoimport --file students.json --type json --db ejemplos --collection Alumnos
mongoimport --file peliculas.csv --type csv --headerline --db ejemplos --collection Peliculas

db.Peliculas.find()
db.Peliculas.find().pretty()
db.Peliculas.find({<condiciones>}, {<campos>}).pretty()

db.Peliculas.find({}, {})
db.Peliculas.find({}, {nombre: 1})
db.Peliculas.find({}, {nombre: 1, codigo_imdb: 1})
db.Peliculas.find({nombre: 'Star Wars'}, {})
db.Peliculas.find({presupuesto: 1000000}, {})
db.Peliculas.find({presupuesto: 1000000, nombre: 'Rocky'}, {})
db.Peliculas.find({presupuesto: 1000000, nombre: 'Rocky'}, {recaudacion: 1})

db.Peliculas.update({<condiciones>}, {<nuevos datos>})

db.Peliculas.remove({<condiciones>})
db.Peliculas.remove({ name: ”Gisela Levin” })
db.Peliculas.remove({ _id: “…” })
db.Peliculas.remove({ _id: ObjectId(“…”) })
db.Peliculas.remove()

________________________________________________________________________
CONSULTAS: find()
________________________________________________________________________

db.Peliculas.find().limit(<cantidad>)
db.Peliculas.find().limit(<cantidad>).skip(<cantidad>)
db.Peliculas.find().sort(<campo>: 1) # ó -1
db.Peliculas.count()
db.Peliculas.find().count()

db.Peliculas.find({presupuesto: 1000000}, {}).limit(3)
db.Peliculas.find({presupuesto: 1000000}, {}).limit(3).skip(5)
db.Peliculas.find({presupuesto: 1000000}, {}).limit(3).skip(50)

db.Peliculas.find({presupuesto: 1000000}, {}).limit(10).sort({})
db.Peliculas.find({presupuesto: 1000000}, {}).limit(10).sort({recaudacion: 1})
db.Peliculas.find({presupuesto: 1000000}, {}).limit(10).sort({recaudacion: -1})
db.Peliculas.find({presupuesto: 1000000}, {}).limit(10).sort({presupuesto: 1, nombre: 1})

db.Peliculas.find({presupuesto: 1000000}, {}).count()
db.Peliculas.find({presupuesto: 1000000}, {}).limit(10).sort({presupuesto: 1, nombre: 1}).count()

________________________________________________________________________
USUARIOS
________________________________________________________________________
> use admin
db.shutdownServer()
db.getUsers()

db.createUser({
  user: "user",
  pwd: "1234",
  roles: []
})

db.updateUser(
  "user",
  {
    roles: [{ role: "read", db: "ejemplos" }]
  }
)

db.dropUser("user")

db.createUser({
  user: "user",
  pwd: "1234",
  roles: [{ role: "read", db: "ejemplos" }]
})

db.createUser({
  user: "user_admin",
  pwd: "1234",
  roles: [{ role: "userAdminAnyDatabase", db: "admin" }]
})

db.createUser({
  user: "root",
  pwd: "1234",
  roles: [{ role: "root", db: "admin" }]
})

show users
db.dropUser("user")
db.dropAllUsers()

> mongod --auth --port 27017 --dbpath data
> mongo -u "user" -p "1234" --authenticationDatabase "admin”

________________________________________________________________________
OPERADORES
________________________________________________________________________

db.Peliculas.find({ nombre: 'Star Wars' }, {})
db.Peliculas.find({ nombre: 'Rocky' }, {})

# $in
db.Peliculas.find({ nombre: {$in: ["Star Wars", "Rocky"]}})

db.Peliculas.find({presupuesto: 1000000}, {})

# $gt, AND implícito
db.Peliculas.find({
  presupuesto: 1000000,
  recaudacion: { $gt: 1000000}
}, {})

db.Peliculas.find({
    presupuesto: 1000000,
    recaudacion: { $gt: 1000000 }
}, {})

# $regex
db.Peliculas.find({ nombre: 'Star Wars' }, {})
db.Peliculas.find({ nombre: /^star/ }, {})
db.Peliculas.find({ nombre: /^star/i }, {})
db.Peliculas.find({ nombre: { $regex: /^star/i }}, {})
db.Peliculas.find({ nombre: /ars$/ })

# $and
db.Peliculas.find({
	nombre: "Star Wars",
	presupuesto: {
		$gt: 1000000
	}
})

db.Peliculas.find({
  $and: [
    { nombre: "Star Wars" },
    { presupuesto: { $gt: 1000000 } }
  ]
})

# $or
db.Peliculas.find({
  $or: [
    { nombre: "Star Wars" },
    { presupuesto: { $gt: 1000000 } }
  ]
})

db.Peliculas.find({
  $or: [
    { nombre: "Star Wars"},
    { presupuesto: {
      $gt: 1000000,
      $lt: 5000000
    }}
  ]
})

# $and + $or
db.Peliculas.find({
	nombre: "Star Wars",
	$or: [
		{ presupuesto: { $gt: 1000000 } },
		{ recaudacion: { $gt: 500000 } }
	]
})

# $distinct
db.Peliculas.distinct("nombre")
db.Alumnos.distinct("name")
db.Alumnos.distinct("scores.type")
db.Alumnos.distinct("scores.type", { _id: { $gt: 5, $lt: 10 }})

# $exists
db.Alumnos.find({ lastname: { $exists: 0 }})
db.Alumnos.find({ lastname: { $exists: 0 }}, { name: 1 })

________________________________________________________________________
FILTRAR POR ANIDADOS
________________________________________________________________________

db.Alumnos.find({ "scores.score": { $gt: 90 } })

# MongoDB verifica cada condición para cada valor de la lista.
# Si todas las condiciones se satisfacen al menos por un valor, traerá ese documento.
db.Alumnos.find({
	"scores.type": "quiz",
	"scores.score": { $gt: 90 }
})

# $elemMatch
# se buscarán documentos que cumplan todas las condiciones en por lo menos un valor de la lista.
db.Alumnos.find({
    scores: { $elemMatch: {
        type: "quiz",
        score: { $gt: 90 }
    }}
})

________________________________________________________________________
AGREGACIÓN
________________________________________________________________________

db.Alumnos.aggregate([])

# $project
db.Alumnos.aggregate([
    { $project: { _id: 0, name: 1 } }
])

db.Alumnos.aggregate([
    { $project: {
        fullname: {$concat: ['$name', ' ', '$lastname']}
    } }
])


# $match
db.Alumnos.aggregate([
    { $match: {
        name: 'Zachary'
    } }
])

db.Alumnos.aggregate([
    { $project: {
        name: 1
    } },
    { $match: {
        name: 'Zachary'
    } }
])

db.Alumnos.aggregate([
    { $match: {
        name: 'Zachary'
    } },
    { $project: {
        name: 1
    } }
])


# $sort
db.Alumnos.aggregate([
    { $project: { name: 1 } },
    { $sort: { name: 1 } }
])


# $unwind
db.Alumnos.aggregate([
    { $unwind: "$scores" }
])


# $group

db.Alumnos.aggregate([
    { $unwind: "$scores" },
    { $group: {
      _id: "$_id", // campo por el cual agrupo
      // nueva columna "promedio"
      promedio: { $avg: "$scores.score" },
      cantidad: { $sum: 1 }
    }}
])

db.Alumnos.aggregate([
    { $unwind: "$scores" },
    { $group: {
      _id: "$_id", // campo por el cual agrupo
      // nueva columna "promedio"
      promedio: { $avg: "$scores.score" },
      cantidad: { $sum: 1 }
    }},
    { $project: {_id: 0, cantidad: 1}}
])

db.Alumnos.aggregate([
  { $unwind: "$scores" },
  { $group: {
    _id: "$scores.type", // agrupo por tipo de examen
    promedio: { $avg: "$scores.score" }
  }}
])

db.Alumnos.aggregate([
  { $unwind: "$scores" },
  { $group: {
    _id: null, // generará un solo grupo
    promedio: { $avg: "$scores.score" }
  }}
])

db.Alumnos.aggregate([
  { $match: {lastname: "Mcconnell"}},
  { $unwind: "$scores" },
  { $group: {
     _id: "$_id",
     cantidad: { $sum: 1 },
     promedio: { $avg: "$scores.score" }
   }},
  { $sort: {_id: 1} }
])