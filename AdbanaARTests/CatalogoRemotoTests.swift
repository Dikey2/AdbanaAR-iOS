import XCTest
@testable import AdbanaAR

final class CatalogoRemotoTests: XCTestCase {
    private func pagina(_ json: String) throws -> PaginaRestaurantes {
        try JSONDecoder().decode(PaginaRestaurantes.self, from: Data(json.utf8))
    }

    func testRestauranteDelSaaSConPresentacionCompleta() throws {
        let p = try pagina("""
        {"current_page":1,"last_page":1,"data":[{"nombre":"La Brasa","slug":"la-brasa","telefono":"999","configuracion":
        {"modalidades":["mesa"],"descripcion":"Desde 1990","horario":"12-22","rubro":"pollerias","lema":"Al carbón",
         "color":"#B23A2B","portada":"https://example.com/p.png","ubicacion_ar":{"latitud":-12,"longitud":-77,"radio_metros":80}}}]}
        """)
        let r = CatalogoRemoto.restaurante(p.data[0])
        XCTAssertTrue(r.remoto)
        XCTAssertEqual(r.rubro, .pollerias)
        XCTAssertEqual(r.lema, "Al carbón")
        XCTAssertEqual(r.colorHex, 0xB23A2B)
        XCTAssertEqual(r.portada, "https://example.com/p.png")
        XCTAssertEqual(r.simbolo, "flame.fill")
        XCTAssertEqual(r.carta.restaurante.configuracion?.horario, "12-22")
    }

    func testConfiguracionVaciaOInvalidaUsaValoresPorDefecto() throws {
        let p = try pagina("""
        {"data":[{"nombre":"Sin datos","slug":"sin-datos","telefono":null,"configuracion":[]},
                 {"nombre":"Raro","slug":"raro","telefono":null,"configuracion":{"rubro":"tacos","color":"rojo","descripcion":"Rico"}}]}
        """)
        let vacio = CatalogoRemoto.restaurante(p.data[0])
        XCTAssertNil(vacio.rubro)
        XCTAssertEqual(vacio.colorHex, CatalogoRemoto.colorPorDefecto)
        XCTAssertEqual(vacio.simbolo, "fork.knife")
        let raro = CatalogoRemoto.restaurante(p.data[1])
        XCTAssertNil(raro.rubro)
        XCTAssertEqual(raro.colorHex, CatalogoRemoto.colorPorDefecto)
        XCTAssertEqual(raro.lema, "Rico")
    }

    func testProductoConModeloIncluidoEnLaAppSeResuelveSinDescarga() async throws {
        let json = #"{"id":1,"nombre":"Pollo","descripcion":null,"precio":"52.00","imagen":null,"modelo_3d":null,"modelo_usdz":"receta:pollo","disponible":true}"#
        let producto = try JSONDecoder().decode(ProductoDTO.self, from: Data(json.utf8))
        let fuente = try await ModelRepository().resolve(producto: producto, slug: "la-brasa",
                                                          api: APIClient(baseURL: URL(string: "http://localhost:8080")!))
        XCTAssertTrue(fuente.hasNativeModel)
    }
}
