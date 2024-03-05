defmodule HiveWorkerTest do
  use ExUnit.Case
  doctest HiveWorker

  test "greets the world" do
    assert HiveWorker.hello() == :world
  end
end
