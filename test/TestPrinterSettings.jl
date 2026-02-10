function test_printer_settings_units_block()
    open("printer_settings/units_for_test.json") do f
        str = read(f, String)
        block = JSON.parse(str, Slicey.PrinterSettings.Units)

        @test block.length == "mm"
        @test block.speed == "mm/s"
        @test block.time == "s"
    end
end

@testset "PrinterSettings" begin
    test_printer_settings_units_block()
end
