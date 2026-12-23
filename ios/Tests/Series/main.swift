import Foundation

// Same seed-5 deal as the two-socket Worker fixture. Always choose the first
// legal tile until the second player blocks and loses the comparison 8 to 6.
let seedFive = [22,6,5,12,46,26,2,14,4,35,0,45,16,33,11,34,23,3,15,1,55,13,25,36,44,66,56,24].map { Tile($0/10,$0%10) }
for length in [3,5,7] {
  var training = Training()
  training.seats = 2
  training.duelSize = .fourteen
  training.bestOf = length
  for hand in 1...((length+1)/2) {
    training.deal(deck: seedFive)
    var t = training.table!
    precondition(t.series?.bestOf == length && t.turn == 1 && t.freeLead == false)
    let opener = Move(tile:Tile(6,6),left:false)
    precondition(t.moves == [opener])
    let before = t
    for invalid: Move? in [nil,Move(tile:t.hands[0][0],left:false),Move(tile:t.hands[1][0],left:false)] {
      t.play(invalid)
      precondition(t.turn==1 && t.revision==before.revision && t.hands==before.hands && t.line.isEmpty)
      precondition(t.seriesScore == [hand-1,0])
    }
    t.play(opener)
    let after = t.revision
    t.play(opener)
    precondition(t.revision==after && t.line.count==1)
    while !t.done {
      let m = t.moves.first.map { t.automaticEnd(for: $0.tile) ?? $0 }
      t.play(m)
      precondition(t.log.count<=56)
    }
    precondition(t.blocked && t.winner==0 && t.award==1 && t.remaining(0)==6 && t.remaining(1)==8)
    precondition(t.seriesScore == [hand,0] && t.seriesOver == (hand == (length+1)/2))
    training.table = t
    training = try JSONDecoder().decode(Training.self,from:JSONEncoder().encode(training))
  }
  training.bestOf = 5
  training.deal(deck:seedFive)
  precondition(training.table?.seriesScore == [0,0] && training.table?.series?.bestOf == 5)
}
var old = Table(2,false,duelSize:.fourteen,leader:0,deck:seedFive)
precondition(old.series==nil && old.turn==0 && old.moves.count==14)
let pairs=Table(4,false,leader:0,series:HandSeries(3),deck:seedFive)
precondition(pairs.series==nil && pairs.turn==0 && pairs.moves.count==7)
print("Best of 3, 5, 7 and forced post-tranque opening passed")

// Review metadata is independent of tip text and missing on legacy saves.
let plain = try JSONDecoder().decode(Step.self, from: Data(#"{"seat":0,"text":"1·2 →","tip":"old"}"#.utf8))
precondition(plain.badge == nil && plain.tipLanguage == nil)
let translated = Step(seat:0,text:"1·2 →",tip:"",badge:.alternative,tipLanguage:"en")
let decoded = try JSONDecoder().decode(Step.self, from: JSONEncoder().encode(translated))
precondition(decoded.badge == .alternative && decoded.tipLanguage == "en")
