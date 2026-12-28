import XCTest
@testable import ArabicFont

final class MaddTests: XCTestCase {
    func testJoining() {
        XCTAssertEqual(Kashida.stretch("هلا وغلا",level:2),"هـلا وغـلا")
        XCTAssertEqual(Kashida.stretch("مَدّ",level:3),"مَــدّ")
        XCTAssertEqual(Kashida.stretch("لا دار ❤️",level:10),"لا دار ❤️")
        XCTAssertEqual(Kashida.stretch("هــلا",level:1),"هلا")
        XCTAssertEqual(Kashida.stretch("مــــد",level:3),"مــد")
    }
}
