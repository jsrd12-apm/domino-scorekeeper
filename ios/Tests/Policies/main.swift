import Foundation

precondition(Training.selectablePolicies == [1,3,4])
var game = Table(2,false,duelSize:.fourteen)
game.turn = 1
game.scoring = .all
game.hands = [[3,14,23],[22,33,12,11,34,13]].map { row in row.map { Tile($0/10,$0%10) } }
game.line = [5,55,56,62,20,4,45,52,24,44,46,63,35,51,10,0,6,66,61].map { [$0/10,$0%10] }
for id in Training.selectablePolicies {
  let move = game.observation.search(id, seed: 17).move
  precondition(move == Move(tile:Tile(1,id == 1 ? 3 : 2),left:false))
}
for legacy in [0,2] {
  var training = Training()
  training.seats = 2
  training.levels[1] = legacy
  training.table = game
  var loaded = try JSONDecoder().decode(Training.self,from:JSONEncoder().encode(training))
  precondition(loaded.levels[1] == legacy)
  loaded.leave()
  loaded.deal()
  precondition(loaded.levels[1] == (legacy == 0 ? 1 : 3))
}
