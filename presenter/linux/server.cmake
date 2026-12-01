set(SERVER_SRC "${CMAKE_CURRENT_SOURCE_DIR}/../../mockup-server")
set(SERVER_BIN "${CMAKE_CURRENT_BINARY_DIR}/mockup-server")
file(GLOB SERVER_DEPS CONFIGURE_DEPENDS "${SERVER_SRC}/*.go" "${SERVER_SRC}/go.mod" "${SERVER_SRC}/go.sum")
add_custom_command(OUTPUT "${SERVER_BIN}"
  COMMAND go build -o "${SERVER_BIN}" .
  WORKING_DIRECTORY "${SERVER_SRC}"
  DEPENDS ${SERVER_DEPS}
  VERBATIM)
add_custom_target(mockup_server ALL DEPENDS "${SERVER_BIN}")
add_dependencies(${BINARY_NAME} mockup_server)
install(PROGRAMS "${SERVER_BIN}" DESTINATION "${CMAKE_INSTALL_PREFIX}" COMPONENT Runtime)
