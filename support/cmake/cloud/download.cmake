include_guard()

function(parse_models_version version out_version out_major)
    set(${out_version} "" PARENT_SCOPE)
    set(${out_major} "" PARENT_SCOPE)

    if("${version}" MATCHES "^(models-)?v?([0-9]+)\\.([0-9]+)(_([0-9]+))?$")
        set(major "${CMAKE_MATCH_2}")
        set(minor "${CMAKE_MATCH_3}")
        set(patch "${CMAKE_MATCH_5}")
        set(${out_version} "${major}.${minor}.${patch}" PARENT_SCOPE)
        set(${out_major} "${major}" PARENT_SCOPE)
    endif()
endfunction()

function(
    download_and_extract
    url
    target_folder
    target_filename
    clean_sub_folder
    preserve_existing)

    set(download_result
        1
        PARENT_SCOPE) # assume failure

    file(
        DOWNLOAD
        ${url}
        ${target_folder}/${target_filename}
        STATUS DOWNLOAD_STATUS
        LOG DOWNLOAD_LOG
        INACTIVITY_TIMEOUT 60)

    set(log_file
        ${target_filename}.log)

    if(NOT
       DOWNLOAD_STATUS
       OR NOT
          DOWNLOAD_STATUS
          EQUAL
          0)
        message(STATUS "FAILED to download ${target_filename} Status: ${DOWNLOAD_STATUS} (see ${log_file} for details)")
        file(
            WRITE
            ${log_file}
            ${DOWNLOAD_LOG})
        return()
    endif()

    set(download_result
        0
        PARENT_SCOPE) # update result status

    if(FORCE_DOWNLOAD_BINARIES AND NOT preserve_existing)
        message(STATUS "Download OK. Removing any old ${target_folder}/${clean_sub_folder}")
        file(
            REMOVE_RECURSE
            ${target_folder}/${clean_sub_folder})
        message(STATUS "Extracting new package... ")
    else()
        message(STATUS "Download OK. Extracting... ")
    endif()

    set(extraction_folder "${target_folder}")
    if(preserve_existing)
        set(extraction_folder "${target_folder}/${clean_sub_folder}")
        file(MAKE_DIRECTORY "${extraction_folder}")
    endif()

    if(target_filename MATCHES "\\.tar\\.xz$")
        set(tar_compression_flag J)
    elseif(target_filename MATCHES "\\.zip$")
        set(tar_compression_flag "")
    else()
        set(tar_compression_flag z)
    endif()

    execute_process(
        COMMAND ${CMAKE_COMMAND} -E tar xf${tar_compression_flag} "${target_folder}/${target_filename}"
        WORKING_DIRECTORY "${extraction_folder}"
        RESULT_VARIABLE STATUS)

    if(STATUS
       AND NOT
           STATUS
           EQUAL
           0)
        message(STATUS "FAILED to unpack ${target_filename}")
        set(download_result
            1
            PARENT_SCOPE) # update status at failed extraction
    endif()

    file(
        REMOVE
        ${target_folder}/${target_filename})
endfunction()

function(
    download
    entity_name
    path
    os_specific_path
    clean_sub_folder
    urls
    used)

    set(merge_models OFF)
    if("${entity_name}" STREQUAL "models")
        if(OVERRIDE_MODELS)
            # Function-local: other packages retain the original force-download setting.
            set(FORCE_DOWNLOAD_BINARIES ON)
        elseif(EXISTS "${os_specific_path}" AND NOT FORCE_DOWNLOAD_BINARIES
               AND NOT EXISTS "${os_specific_path}/.package-version")
            set(merge_models ON)
            message(STATUS "Models version marker missing, merging ${MODELS_TAG_URL}.")
        elseif(EXISTS "${os_specific_path}" AND NOT FORCE_DOWNLOAD_BINARIES)
            set(installed_version "unknown")
            if(EXISTS "${os_specific_path}/.package-version")
                file(READ "${os_specific_path}/.package-version" installed_version)
                string(STRIP "${installed_version}" installed_version)
            endif()

            parse_models_version("${installed_version}" installed_numeric_version installed_major)
            parse_models_version("${DEFAULT_MODELS_VERSION}" default_numeric_version default_major)
            if(NOT "${installed_numeric_version}" STREQUAL "" AND NOT "${default_numeric_version}" STREQUAL ""
               AND (default_numeric_version VERSION_GREATER installed_numeric_version OR installed_major GREATER default_major))
                set(merge_models ON)
                message(STATUS "Installed models version: ${installed_version}, requested: ${MODELS_TAG_URL}. Merging models.")
            elseif("${installed_numeric_version}" STREQUAL "" OR "${default_numeric_version}" STREQUAL ""
                   OR NOT installed_numeric_version VERSION_EQUAL default_numeric_version)
                message(WARNING
                    "Installed models version: ${installed_version}, requested: ${MODELS_TAG_URL}. "
                    "Keeping existing models. Set -DOVERRIDE_MODELS=ON to merge the requested version.")
            endif()
        endif()
    endif()

    if(NOT used AND NOT FORCE_DOWNLOAD_BINARIES)
        message(STATUS "${entity_name} not used, skipping")
        return()
    elseif(NOT
       FORCE_DOWNLOAD_BINARIES
       AND NOT
           merge_models
       AND EXISTS
           ${os_specific_path})
        message(STATUS "${entity_name} already exists, skipping")
        return()
    endif()

    foreach(
        url
        IN
        LISTS urls)
        if(url MATCHES "\\.tar\\.xz($|\\?)")
            set(package_name
                "${entity_name}.tar.xz")
        elseif(url MATCHES "\\.zip($|\\?)")
            set(package_name
                "${entity_name}.zip")
        else()
            set(package_name
                "${entity_name}.7z")
        endif()

        message(STATUS "Downloading ${package_name} from ${url}")

        set(preserve_existing OFF)
        if("${entity_name}" STREQUAL "models")
            set(preserve_existing ON)
        endif()
        download_and_extract(
            ${url}
            ${path}
            ${package_name}
            ${clean_sub_folder}
            ${preserve_existing})

        if(${download_result}
           EQUAL
           0)
            if("${entity_name}" STREQUAL "models" AND IS_DIRECTORY "${os_specific_path}")
                file(WRITE "${os_specific_path}/.package-version" "${MODELS_TAG_URL}\n")
                unset(OVERRIDE_MODELS CACHE)
            endif()
            return()
        endif()

    endforeach()

endfunction()
