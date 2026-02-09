struct Units
    length::String
    speed::String
    time::String
end

struct BuildStage
    length::Float32
    width::Float32
end

struct Projector
    resolution::String
end

struct DLPPrinterSettings
    build_stage::BuildStage
    projector::Projector
end

const AllPrinterSettings = Union{
    DLPPrinterSettings
}

struct PrinterSettings
    settings::DLPPrinterSettings
    units::Units
end

struct MyTestStruct
    units::Units
end

StructTypes.StructType(::Type{Units}) = StructTypes.Struct()
StructTypes.StructType(::Type{BuildStage}) = StructTypes.Struct()
StructTypes.StructType(::Type{Projector}) = StructTypes.Struct()
StructTypes.StructType(::Type{DLPPrinterSettings}) = StructTypes.Struct()
StructTypes.StructType(::Type{PrinterSettings}) = StructTypes.Struct()

function parse_printer_settings(settings_file::String)
    return open(settings_file) do f
        str = read(f, String)
        @show str
        settings = JSON.parse(str, PrinterSettings)
        return settings
    end
end
