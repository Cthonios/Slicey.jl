module Settings

using JSON

struct Units
    length::String
    speed::String
    time::String
end

struct BuildStage
    length::Float32
    width::Float32
end

struct Geometry
    default_type::String
    default_parallelism_method::String
    default_search_method::String
end

struct Projector
    resolution::String
end

struct DLPPrinterSettings
    build_stage::BuildStage
    projector::Projector
end

const PrinterSettings = Union{
    DLPPrinterSettings
}

struct SlicerSettings
    geometry::Geometry
    printer::PrinterSettings
    units::Units
end

function parse_settings(settings_file::String)
    return open(settings_file) do f
        str = read(f, String)
        settings = JSON.parse(str, SlicerSettings)
        return settings
    end
end

end # module PrinterSettings
