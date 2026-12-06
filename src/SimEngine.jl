module SimEngine

export version

"""
    version()

Return the version of SimEngine as a `VersionNumber`.
"""
version() = pkgversion(@__MODULE__)

end # module SimEngine
